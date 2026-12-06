require "test_helper"
require "ostruct"

# A user on a model that rejects a forced tool_choice (claude-sonnet-5-5 and
# others) still gets AI categorization: the job retries once with tool_choice
# auto, and later calls on that model skip the rejected attempt.
class Provider::Anthropic::Concerns::OutputToolCallTest < ActiveSupport::TestCase
  REJECTING_MODEL = "claude-sonnet-5-5".freeze

  setup do
    Provider::Anthropic::Concerns::OutputToolCall.forget_rejecting_models!
    @transactions = [ { id: "txn_1", name: "McDonalds", amount: 20, classification: "expense" } ]
    @user_categories = [ { id: "cat_food", name: "Fast Food", classification: "expense" } ]
  end

  teardown do
    Provider::Anthropic::Concerns::OutputToolCall.forget_rejecting_models!
  end

  test "retries with tool_choice auto when the model rejects a forced tool call" do
    sent = []
    messages = mock
    messages.expects(:create).twice.with { |params| sent << params; true }
      .raises(tool_choice_rejection).then.returns(categorization_response)
    client = stub(messages: messages)

    result = categorizer(client, REJECTING_MODEL).auto_categorize

    assert_equal "Fast Food", result.first.category_name
    assert_equal({ type: "tool", name: "report_categorizations", disable_parallel_tool_use: true }, sent.first[:tool_choice])
    assert_equal({ type: "auto", disable_parallel_tool_use: true }, sent.last[:tool_choice])
    assert_includes sent.last[:system_], "report_categorizations"
  end

  test "skips the forced attempt for a model already seen rejecting it" do
    rejecting = mock
    rejecting.expects(:create).twice.raises(tool_choice_rejection).then.returns(categorization_response)
    categorizer(stub(messages: rejecting), REJECTING_MODEL).auto_categorize

    sent = []
    messages = mock
    messages.expects(:create).once.with { |params| sent << params; true }.returns(categorization_response)
    categorizer(stub(messages: messages), REJECTING_MODEL).auto_categorize

    assert_equal "auto", sent.first[:tool_choice][:type]
  end

  test "re-raises any other bad request" do
    messages = mock
    messages.expects(:create).once.raises(bad_request("max_tokens: must be at least 1"))

    assert_raises(Anthropic::Errors::BadRequestError) do
      categorizer(stub(messages: messages), REJECTING_MODEL).auto_categorize
    end
  end

  test "re-raises an unrelated bad request that mentions tool_choice without caching the model" do
    failing = mock
    failing.expects(:create).once.raises(bad_request("tool_choice: name must match one of the provided tools"))

    assert_raises(Anthropic::Errors::BadRequestError) do
      categorizer(stub(messages: failing), REJECTING_MODEL).auto_categorize
    end

    sent = []
    messages = mock
    messages.expects(:create).once.with { |params| sent << params; true }.returns(categorization_response)
    categorizer(stub(messages: messages), REJECTING_MODEL).auto_categorize

    assert_equal "tool", sent.first[:tool_choice][:type]
  end

  test "re-raises a near-match tool_choice not-supported bad request without caching the model" do
    failing = mock
    failing.expects(:create).once.raises(bad_request('tool_choice: type "toolbox" is not supported.'))

    assert_raises(Anthropic::Errors::BadRequestError) do
      categorizer(stub(messages: failing), REJECTING_MODEL).auto_categorize
    end

    sent = []
    messages = mock
    messages.expects(:create).once.with { |params| sent << params; true }.returns(categorization_response)
    categorizer(stub(messages: messages), REJECTING_MODEL).auto_categorize

    assert_equal "tool", sent.first[:tool_choice][:type]
  end

  test "still fails loudly when the model answers without the tool" do
    messages = mock
    messages.expects(:create).twice.raises(tool_choice_rejection)
      .then.returns(response_with(content: [ OpenStruct.new(type: :text, text: "Fast Food") ]))

    assert_raises(Provider::Anthropic::Error) do
      categorizer(stub(messages: messages), REJECTING_MODEL).auto_categorize
    end
  end

  private

    def categorizer(client, model)
      Provider::Anthropic::AutoCategorizer.new(
        client, model: model, transactions: @transactions, user_categories: @user_categories
      )
    end

    def tool_choice_rejection
      bad_request('tool_choice: type "tool" and "any" are not supported for this model.')
    end

    def bad_request(message)
      Anthropic::Errors::BadRequestError.new(
        url: URI("https://api.anthropic.com/v1/messages"),
        status: 400,
        headers: {},
        body: { type: "error", error: { type: "invalid_request_error", message: message } },
        request: nil,
        response: nil
      )
    end

    def categorization_response
      response_with(content: [
        OpenStruct.new(
          type: :tool_use,
          id: "toolu_1",
          name: "report_categorizations",
          input: { "categorizations" => [ { "transaction_id" => "txn_1", "category_name" => "Fast Food" } ] }
        )
      ])
    end

    def response_with(content:)
      OpenStruct.new(
        id: "msg_test",
        model: REJECTING_MODEL,
        content: content,
        usage: OpenStruct.new(input_tokens: 50, output_tokens: 25)
      )
    end
end
