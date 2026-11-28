require "file_utils"
require "random/secure"
require "./spec_helper"

describe "git-index-deploy" do
  it "passes the payload literally and runs the hooks around each repository's update" do
    dir = File.join(Dir.tempdir, "serf-handler-spec-#{Random::Secure.hex(12)}")
    Dir.mkdir(dir, 0o700)
    updated = File.join(dir, "updated repo")
    failed = File.join(dir, "failed repo")
    marker = File.join(dir, "pwned")
    payload = %(x; : > "#{marker}")
    cwd = Dir.current

    env = {"HOME" => nil, "PATH" => dir, "SERF_HANDLER_SPEC_DIR" => dir}
    original_env = (env.keys + %w[SERF_DEPLOY_PAYLOAD SERF_DEPLOY_HASH SERF_DEPLOY_PATH SERF_DEPLOY_URL])
      .to_h { |key| {key, ENV[key]?} }
    env.each { |key, value| ENV[key] = value }

    git_index = File.join(dir, "git-index")
    File.write(git_index, <<-'SH')
      #!/bin/sh
      dir=$SERF_HANDLER_SPEC_DIR
      printf '%s\n' "$#" "$@" > "$dir/args"
      printf '%s\n' 'invalid line' 'hash: missing-url-separator' \
        "missing: $dir/missing repo|url" "good: $dir/updated repo|good-url" "bad: $dir/failed repo|bad-url"
      SH
    File.chmod(git_index, 0o700)
    git = File.join(dir, "git")
    File.write(git, <<-'SH')
      #!/bin/sh
      printf 'git|%s|%s\n' "$PWD" "$*" >> "$SERF_HANDLER_SPEC_DIR/log"
      [ "$PWD" != "$SERF_HANDLER_SPEC_DIR/failed repo" ]
      SH
    File.chmod(git, 0o700)

    [updated, failed].each do |repo|
      Dir.mkdir(repo)
      %w[before-deploy on-deploy-success on-deploy-failure after-deploy].each do |hook|
        path = File.join(repo, ".serf-#{hook}")
        File.write(path, <<-'SH')
          #!/bin/sh
          printf '%s|%s|%s|%s|%s|%s\n' "${0##*/}" "$PWD" "$SERF_DEPLOY_HASH" "$SERF_DEPLOY_PATH" \
            "$SERF_DEPLOY_URL" "$SERF_DEPLOY_PAYLOAD" >> "$SERF_HANDLER_SPEC_DIR/log"
          SH
        File.chmod(path, 0o700)
      end
    end

    output = IO::Memory.new
    SerfHandler.run(["-t", "event", "-n", "git-index-deploy", "-p", payload], {} of String => String, IO::Memory.new, output)

    output.to_s.should be_empty
    File.exists?(marker).should be_false
    home = System::User.find_by(id: LibC.getuid.to_s).home_directory
    File.read_lines(File.join(dir, "args")).should eq ["4", "-d", File.join(home, ".git-index.db"), "-q", payload]
    File.read_lines(File.join(dir, "log")).should eq [
      ".serf-before-deploy|#{updated}|good|#{updated}|good-url|#{payload}",
      "git|#{updated}|fetch --all",
      "git|#{updated}|pull",
      ".serf-on-deploy-success|#{updated}|good|#{updated}|good-url|#{payload}",
      ".serf-after-deploy|#{updated}|good|#{updated}|good-url|#{payload}",
      ".serf-before-deploy|#{failed}|bad|#{failed}|bad-url|#{payload}",
      "git|#{failed}|fetch --all",
      ".serf-on-deploy-failure|#{failed}|bad|#{failed}|bad-url|#{payload}",
      ".serf-after-deploy|#{failed}|bad|#{failed}|bad-url|#{payload}",
    ]
    Dir.current.should eq cwd
    original_env.each do |key, value|
      ENV[key]?.should eq value unless env.has_key?(key)
    end
  ensure
    original_env.try &.each { |key, value| ENV[key] = value }
    FileUtils.rm_rf(dir) if dir
  end
end
