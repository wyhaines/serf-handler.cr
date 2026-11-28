require "./serf-handler/*"

require "json"

module SerfHandler
  class Mem
    class_property desc : String = ""
  end

  Tasks = TaskList.new

  def describe(*strings)
    last_line = ""
    description = String.build do |str|
      strings.each do |line|
        if !last_line.empty? && last_line[-1] !~ /\s/ && line[0] !~ /\s/
          str << " #{line}"
        else
          str << line
        end
        last_line = line
      end
    end

    Mem.desc = description
  end

  def on(type = :query, name = nil, order = 0, &block : SerfHandler::Event -> String?)
    type = :event if type == :user
    type ||= :query

    desc = Mem.desc
    Mem.desc = ""
    Tasks << Task.new(type, name, order, desc, &block)
  end

  def self.run(args = ARGV, env = ENV, input = STDIN, output = STDOUT, error = STDERR) : Nil
    result = run_tasks(event(args, env, input, output))

    unless result.empty?
      output << (result.size > 1 ? result.to_json : result.first.to_s)
    end
  rescue ex : Cli::UsageError
    error.puts "Error: #{ex.message}"
    error.puts ex.usage
    exit 1
  end

  def self.event(args = ARGV, env = ENV, input = STDIN, output = STDOUT) : Event?
    config = Cli.new(args, output)
    under_serf = env.has_key?("SERF_EVENT")
    serf_type = Event.env_serf_event(env)
    return if under_serf && !serf_type && !config.explicit?("type")

    serf_name = case serf_type
                when :query then env["SERF_QUERY_NAME"]?
                when :event then env["SERF_USER_EVENT"]?
                end

    type = config["type"].as(Symbol)
    type = serf_type || type unless config.explicit?("type")
    name = config["name"].as(String)
    name = serf_name || name unless config.explicit?("name")
    payload = config["payload"].as(String)
    if under_serf && !config.explicit?("payload")
      payload = input.gets_to_end.strip
    end

    Event.new(type: type, name: name, payload: payload)
  end

  # def self.find_serf_handler_directories
  #   sources = [] of String
  #   sources << File.join(Dir.pwd,".serf-handler")
  #   sources << File.join(Dir.home, ".serf-handler") if Dir.home rescue nil
  #   sources << "/etc/serf/handlers/.serf-handler"
  #   sources.select {|s| FileTest.exist?(s)}
  # end

  def self.run_tasks(event = self.event)
    result = [] of String?
    return result unless event

    Tasks.sort.each do |task|
      next if task.type && task.type != event.type
      begin
        if task.type == :event && (task.name.to_s.empty? || task.name.to_s == event.name.to_s)
          task.call event
        elsif task.type == :query && (task.name.to_s.empty? || task.name.to_s == event.name.to_s)
          result << task.call(event)
        end
      rescue e : Exception
        result << "ERROR: #{e}"
      end
    end

    result
  end
end

require "./serf-handler/events/*"
