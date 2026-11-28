require "option_parser"

module SerfHandler
  class Cli < Hash(String, String | Symbol)
    class UsageError < Exception
      getter usage : String

      def initialize(message : String, @usage : String)
        super(message)
      end
    end

    @explicit = Set(String).new

    def initialize(args = ARGV, output = STDOUT)
      super()

      self["type"] = :query
      self["name"] = "list-handlers"
      self["payload"] = ""

      OptionParser.new do |opts|
        opts.banner = "serf-handler v#{SerfHandler::VERSION}\n\nUsage: serf-handler [options]\n\nWhen given CLI options, payload items that are normally passed to the handler via Serf can be specified manually."
        opts.separator ""
        opts.on("-t TYPE", "--type TYPE", "The type of request to trigger -- a query or an event. Defaults to a query.") do |type|
          if type == "query"
            self["type"] = :query
          elsif type == "event" || type == "user"
            self["type"] = :event
          else
            raise UsageError.new("Unknown type #{type}", opts.to_s)
          end
          @explicit << "type"
        end
        opts.on("-n NAME", "--name NAME", "The name of the query or event to trigger.") do |name|
          self["name"] = name
          @explicit << "name"
        end
        opts.on("-p PAYLOAD", "--payload PAYLOAD", "The payload to deliver to the event handler that processes the request.") do |payload|
          self["payload"] = payload
          @explicit << "payload"
        end
        opts.on("-v", "--version", "Output #{self.class.version_string}") do
          output.puts self.class.version_string
          exit
        end
        opts.on("-h", "--help", "Show this help") do
          output.puts opts
          exit
        end
        opts.missing_option do |flag|
          raise UsageError.new("#{flag} requires a value", opts.to_s)
        end
        opts.invalid_option do |flag|
          raise UsageError.new("#{flag} is not a valid option", opts.to_s)
        end
      end.parse(args.dup)
    end

    def explicit?(key : String) : Bool
      @explicit.includes?(key)
    end

    def self.version_string
      "serf-handler v#{SerfHandler::VERSION}-crystal"
    end
  end
end
