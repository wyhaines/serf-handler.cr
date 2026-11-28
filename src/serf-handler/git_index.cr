require "system/user"

lib LibC
  fun getuid : UidT
end

# :nodoc:
module SerfHandler::GitIndex
  def self.run(args : Array(String)) : String
    # Crystal 1.0's Path.home requires HOME. Resolve the Unix account ourselves if it is unset.
    home = ENV["HOME"]?.presence || System::User.find_by(id: LibC.getuid.to_s).home_directory
    output = IO::Memory.new
    Process.run("git-index", ["-d", File.join(home, ".git-index.db")] + args, output: output, error: Process::Redirect::Inherit)
    output.to_s
  rescue ex : IO::Error
    STDERR.puts ex.message
    ""
  end

  def self.run_in_repo(command : String, args : Array(String), repo : String, env : Process::Env = nil) : Bool
    Process.run(command, args, chdir: repo, env: env, output: Process::Redirect::Inherit, error: Process::Redirect::Inherit).success?
  rescue ex : IO::Error
    STDERR.puts ex.message
    false
  end

  def self.run_hook(hook : String, repo : String, env : Process::Env) : Nil
    run_in_repo("./#{hook}", [] of String, repo, env) if File.exists?(File.join(repo, hook))
  end
end
