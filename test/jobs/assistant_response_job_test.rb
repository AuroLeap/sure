require "test_helper"

class AssistantResponseJobTest < ActiveJob::TestCase
  setup do
    @chat = chats(:two)
    @user_message = @chat.messages.create!(type: "UserMessage", content: "What is my net worth?", ai_model: "gpt-4.1")
    @pending = AssistantMessage.create!(chat: @chat, content: "", ai_model: "gpt-4.1", status: :pending)
  end

  test "answers a pending turn" do
    UserMessage.any_instance.expects(:request_response).with(assistant_message: @pending).once

    AssistantResponseJob.perform_now(@user_message, @pending)
  end

  # The user was shown an error and Retry while the job sat in the queue, so
  # it must not run the turn behind that error.
  test "skips a turn the chat gave up on while the job was queued" do
    @pending.update_columns(status: "failed")
    UserMessage.any_instance.expects(:request_response).never

    AssistantResponseJob.perform_now(@user_message, AssistantMessage.find(@pending.id))
  end

  test "running_for? finds this reply's job on a live worker" do
    use_sidekiq_adapter
    stub_running_jobs(sidekiq_work(AssistantResponseJob.new(@user_message, @pending)))

    assert AssistantResponseJob.running_for?(@pending)
  end

  test "running_for? ignores other replies and other jobs" do
    other = AssistantMessage.create!(chat: @chat, content: "", ai_model: "gpt-4.1", status: :pending)
    use_sidekiq_adapter
    stub_running_jobs(
      sidekiq_work(AssistantResponseJob.new(@user_message, other)),
      sidekiq_work(SyncJob.new(@pending))
    )

    assert_not AssistantResponseJob.running_for?(@pending)
  end

  # Unreadable heartbeat state must not keep a bubble spinning: the watchdog
  # falls back to its plain timeout.
  test "running_for? reads as not running when Redis cannot be reached" do
    use_sidekiq_adapter
    Sidekiq::WorkSet.stubs(:new).raises(RedisClient::CannotConnectError, "connection refused")

    assert_not AssistantResponseJob.running_for?(@pending)
  end

  test "running_for? does not consult Sidekiq under another queue adapter" do
    Sidekiq::WorkSet.expects(:new).never

    assert_not AssistantResponseJob.running_for?(@pending)
  end

  private

    def use_sidekiq_adapter
      AssistantResponseJob.stubs(:queue_adapter_name).returns("sidekiq")
    end

    def stub_running_jobs(*works)
      Sidekiq::WorkSet.stubs(:new).returns(works.map { |work| [ "worker:1", "tid", work ] })
    end

    # Builds a running job the way Sidekiq publishes it: the ActiveJob adapter
    # pushes the serialized job through `Sidekiq::ActiveJob::Wrapper`, the
    # processor records `{queue, payload: <job JSON>, run_at}`, and WorkSet
    # loads that hash back into a Sidekiq::Work.
    def sidekiq_work(job)
      item = {
        "class" => "Sidekiq::ActiveJob::Wrapper",
        "wrapped" => job.class.name,
        "queue" => job.queue_name,
        "args" => [ job.serialize ],
        "jid" => SecureRandom.hex(12)
      }
      state = { queue: job.queue_name, payload: Sidekiq.dump_json(item), run_at: Time.now.to_i }

      Sidekiq::Work.new("worker:1", "tid", Sidekiq.load_json(Sidekiq.dump_json(state)))
    end
end
