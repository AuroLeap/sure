require "sidekiq/api"

class AssistantResponseJob < ApplicationJob
  queue_as :high_priority

  def perform(message, assistant_message = nil)
    # The chat watchdog may have given up on this turn while the job waited in
    # the queue (a blank bubble it destroys never deserializes, and
    # `discard_on` drops the job). A partial one it demotes to `failed` still
    # loads, and the user has already been shown an error and a Retry button
    # for it, so answering now would act on their data behind that error.
    return if assistant_message && !assistant_message.pending?

    message.request_response(assistant_message: assistant_message)
  end

  class << self
    # Whether a live Sidekiq worker is executing this job for
    # `assistant_message` right now. Read from Sidekiq's process heartbeat,
    # which republishes each process's running jobs every 10 seconds and lets
    # them expire 60 seconds after the process stops beating, so a worker that
    # died mid-turn drops out within about a minute.
    #
    # A job picked up in the last ten seconds is not published yet, so a reply
    # that waited in the queue for nearly the whole timeout can still be
    # reported as lost. Its job then stops at its first round of tool calls
    # (`Assistant::Builtin`), so nothing changes behind the error.
    #
    # Fails closed: when Sidekiq is not the queue adapter or Redis cannot be
    # read, the chat watchdog falls back to its plain timeout.
    def running_for?(assistant_message)
      return false unless queue_adapter_name == "sidekiq"

      global_id = assistant_message.to_global_id.to_s
      Sidekiq::WorkSet.new.any? { |_process, _thread, work| for_message?(work.job, global_id) }
    rescue => e
      Rails.logger.warn("AssistantResponseJob.running_for? could not read Sidekiq: #{e.class}: #{e.message}")
      false
    end

    private
      # The ActiveJob wrapper carries the serialized job as its only argument;
      # its `arguments` hold each record as a GlobalID.
      def for_message?(job, global_id)
        return false unless job.display_class == name

        Array(job.args.first&.dig("arguments")).any? do |argument|
          argument.is_a?(Hash) && argument["_aj_globalid"] == global_id
        end
      end
  end
end
