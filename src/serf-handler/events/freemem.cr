include SerfHandler

describe "Return current memory and swap status as a csv"

on :query, "freemem" do |_event|
  data = `free -ht`.chomp
  lines = data.split("\n").map(&.split(/\s+/))
  maxlength = lines.max_of(&.size)
  lines = Array(Array(String)).new(lines.size) { Array(String).new(maxlength) { "" } }
  data.split("\n").map(&.split(/\s+/))
    .each_with_index do |line, pos|
      line.each_with_index do |field, inner_pos|
        lines[pos][inner_pos] = field
      end
    end
  String.build do |str|
    lines.map do |line|
      str << Array(String).new(maxlength) { |_| "" }
        .zip(line)
        .map do |pair|
          pair.to_a.sort_by { |item| item }
            .last
        end
        .map { |item| "\"#{item}\"" }
        .join(",")
      str << "\n"
    end
  end
rescue e : Exception
  pp e           # ameba:disable Lint/DebugCalls -- Preserve exception output.
  pp e.backtrace # ameba:disable Lint/DebugCalls -- Preserve backtrace output.
  raise e
end
