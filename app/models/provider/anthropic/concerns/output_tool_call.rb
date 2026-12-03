# Sends a structured-output request that answers through one tool.
#
# The Anthropic jobs in this folder (categorizer, merchant detection and
# enhancement, statement and PDF extraction, bill setup) get their result as
# the input of a single tool call. They used to force that call with
# `tool_choice: { type: "tool" }`, but some current Claude models (for example
# claude-sonnet-5-5 and claude-opus-5-5) reject a forced tool_choice with a
# 400, so every call failed on those models.
#
# This concern keeps the forced call for models that accept it. When a model
# rejects it, the request is sent again once with `tool_choice: auto` and a
# system line naming the tool, and the model is remembered so later calls in
# the same process skip the failed attempt. A 400 costs no tokens. If the model
# then answers without the tool, the caller's existing "did not invoke" error
# still fires, so nothing fails silently.
module Provider::Anthropic::Concerns::OutputToolCall
  extend ActiveSupport::Concern

  # Model ids seen rejecting a forced tool_choice in this process.
  MODELS_REJECTING_FORCED_TOOL_CHOICE = Concurrent::Set.new

  def self.forget_rejecting_models!
    MODELS_REJECTING_FORCED_TOOL_CHOICE.clear
  end

  private

    # Contract:
    #   Inputs:  system: String (the job's instructions)
    #            messages: Array (Messages API message params)
    #            tool: Hash (the single output tool definition, with :name)
    #   Outputs: the Messages API response from client.messages.create
    #   Raises:  Anthropic::Errors::APIError for any failure other than a
    #            rejected forced tool_choice
    def create_with_output_tool(system:, messages:, tool:)
      tool_name = tool[:name] || tool["name"]
      params = { model: model, max_tokens: max_tokens, messages: messages, tools: [ tool ] }

      unless MODELS_REJECTING_FORCED_TOOL_CHOICE.include?(model)
        begin
          return client.messages.create(
            **params,
            system_: system,
            tool_choice: { type: "tool", name: tool_name, disable_parallel_tool_use: true }
          )
        rescue Anthropic::Errors::BadRequestError => e
          raise unless forced_tool_choice_rejected?(e)
          MODELS_REJECTING_FORCED_TOOL_CHOICE.add(model)
        end
      end

      client.messages.create(
        **params,
        system_: "#{system}\n\nGive your answer only by calling the #{tool_name} tool, exactly once.",
        tool_choice: { type: "auto", disable_parallel_tool_use: true }
      )
    end

    # The API answers a forced tool_choice on such a model with a 400 whose
    # message names tool_choice; any other 400 is a real error and re-raised.
    def forced_tool_choice_rejected?(error)
      body_message = error.body.dig(:error, :message) if error.respond_to?(:body) && error.body.is_a?(Hash)
      text = [ body_message, error.message ].compact.join(" ")
      text.include?("tool_choice")
    end
end
