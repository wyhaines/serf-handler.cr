require "./spec_helper"

describe SerfHandler do
  around_each do |example|
    task = SerfHandler::Task.new(:query, "spec-echo", &.payload)
    SerfHandler::Tasks << task
    example.run
  ensure
    SerfHandler::Tasks.delete(task) if task
  end

  it "dispatches a Serf query and strips its input" do
    env = {"SERF_EVENT" => "query", "SERF_QUERY_NAME" => "spec-echo"}
    input = IO::Memory.new("  from Serf\n")
    output = IO::Memory.new

    SerfHandler.run([] of String, env, input, output)

    output.to_s.should eq "from Serf"
    input.pos.should eq input.size
  end

  it "takes a Serf user event's name from SERF_USER_EVENT" do
    env = {"SERF_EVENT" => "user", "SERF_USER_EVENT" => "spec-event"}
    event = SerfHandler.event([] of String, env, IO::Memory.new("hi\n"))

    event.should eq SerfHandler::Event.new(type: :event, name: "spec-event", payload: "hi")
  end

  it "dispatches using only CLI flags for a manual invocation" do
    input = IO::Memory.new("unread")
    output = IO::Memory.new

    SerfHandler.run(%w[-t query -n spec-echo -p manual], {} of String => String, input, output)

    output.to_s.should eq "manual"
    input.pos.should eq 0
  end

  it "does not read input or use Serf name variables without SERF_EVENT" do
    env = {"SERF_QUERY_NAME" => "spec-echo"}
    input = IO::Memory.new("unread")
    event = SerfHandler.event([] of String, env, input)

    event.should eq SerfHandler::Event.new(type: :query, name: "list-handlers", payload: "")
    input.pos.should eq 0
  end

  it "lets explicit CLI flags override Serf values" do
    env = {"SERF_EVENT" => "user", "SERF_USER_EVENT" => "spec-event"}
    input = IO::Memory.new("unread")
    output = IO::Memory.new

    SerfHandler.run(%w[-t query -n spec-echo -p cli], env, input, output)

    output.to_s.should eq "cli"
    input.pos.should eq 0
  end

  it "keeps the Serf name and payload when only the CLI type is set" do
    env = {"SERF_EVENT" => "user", "SERF_USER_EVENT" => "spec-echo"}
    output = IO::Memory.new

    SerfHandler.run(%w[--type query], env, IO::Memory.new("from Serf"), output)

    output.to_s.should eq "from Serf"
  end

  it "falls back to the CLI default when Serf does not supply a name" do
    event = SerfHandler.event([] of String, {"SERF_EVENT" => "query"}, IO::Memory.new)

    event.should eq SerfHandler::Event.new(type: :query, name: "list-handlers", payload: "")
  end

  it "ignores Serf member events unless the CLI type is set" do
    env = {"SERF_EVENT" => "member-join"}
    input = IO::Memory.new("unread")
    output = IO::Memory.new

    SerfHandler.run(%w[-n spec-echo], env, input, output)

    output.to_s.should be_empty
    input.pos.should eq 0

    SerfHandler.run(%w[-t query -n spec-echo -p cli], env, input, output)

    output.to_s.should eq "cli"
  end

  it "registers built-in handlers without dispatching when required" do
    code = <<-CRYSTAL
      require "./src/serf-handler"
      abort "missing handler" unless SerfHandler::Tasks.any? { |task| task.name == "list-handlers" }
      CRYSTAL
    output = IO::Memory.new
    status = Process.run("crystal", ["eval", code], env: {"SERF_EVENT" => nil},
      chdir: File.expand_path("..", __DIR__), output: output, error: STDERR)

    status.success?.should be_true
    output.to_s.should be_empty
  end

  it "prints a usage error without a backtrace and exits 1" do
    output = IO::Memory.new
    error = IO::Memory.new
    status = Process.run("crystal", %w[run src/main.cr -- -t],
      chdir: File.expand_path("..", __DIR__), output: output, error: error)

    status.exit_code.should eq 1
    output.to_s.should be_empty
    error.to_s.should start_with "Error: -t requires a value\n"
    error.to_s.should contain "Usage: serf-handler [options]"
    error.to_s.should_not contain "Unhandled exception"
    error.to_s.should_not contain "\n  from "
  end
end
