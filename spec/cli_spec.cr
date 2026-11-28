require "./spec_helper"

describe SerfHandler::Cli do
  it "returns a version string" do
    SerfHandler::Cli.version_string.should match(/serf-handler v#{SerfHandler::VERSION}-crystal/)
  end

  it "has reasonable defaults" do
    config = SerfHandler::Cli.new([] of String)

    config["type"].should eq :query
    config["name"].should eq "list-handlers"
    config["payload"].should eq ""
    config.explicit?("type").should be_false
    config.explicit?("name").should be_false
    config.explicit?("payload").should be_false
  end

  it "accepts query type" do
    config = SerfHandler::Cli.new(%w[-t query])

    config["type"].should eq :query
    config.explicit?("type").should be_true
  end

  it "accepts event type" do
    config = SerfHandler::Cli.new(%w[-t event])

    config["type"].should eq :event
  end

  it "accepts user type" do
    config = SerfHandler::Cli.new(%w[--type user])

    config["type"].should eq :event
  end

  it "accepts a payload value" do
    config = SerfHandler::Cli.new(%w[-p test])

    config["payload"].should eq "test"
    config.explicit?("payload").should be_true
  end

  it "accepts an arbitrary name" do
    config = SerfHandler::Cli.new(%w[--name xyzzy])

    config["name"].should eq "xyzzy"
    config.explicit?("name").should be_true
  end

  it "requires values for the type, name, and payload options" do
    %w[-t --type -n --name -p --payload].each do |flag|
      error = expect_raises(SerfHandler::Cli::UsageError, "#{flag} requires a value") do
        SerfHandler::Cli.new([flag])
      end
      error.usage.should contain "Usage: serf-handler [options]"
    end
  end

  it "rejects unknown types" do
    expect_raises(SerfHandler::Cli::UsageError, "Unknown type bogus") do
      SerfHandler::Cli.new(%w[-t bogus])
    end
  end

  it "rejects invalid options" do
    expect_raises(SerfHandler::Cli::UsageError, "-x is not a valid option") do
      SerfHandler::Cli.new(%w[-x])
    end
  end
end
