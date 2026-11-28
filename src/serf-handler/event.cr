module SerfHandler
  struct Event
    getter name : String
    getter type : Symbol
    getter payload : String

    def initialize(
      type : Symbol? = nil,
      name : String? = nil,
      payload : String? = nil,
      env = ENV,
    )
      @type = type || Event.env_serf_event(env) || :query
      @name = name || (
        @type == :query ? env["SERF_QUERY_NAME"]?.to_s : env["SERF_USER_EVENT"]?.to_s
      )
      @type = :event if @type == :user
      @payload = payload || (env.has_key?("SERF_EVENT") ? STDIN.gets_to_end.strip : "")
    end

    def self.env_serf_event(env = ENV) : Symbol?
      return unless env.has_key?("SERF_EVENT")

      case env["SERF_EVENT"].downcase
      when "user", "event"
        :event
      when "query"
        :query
      end
    end
  end
end
