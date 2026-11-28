include SerfHandler

describe "Returns a list of all repositories that git-index knows of, if",
  "git-index is available to execute."

on :query, "git-index-list" do |_event|
  SerfHandler::GitIndex.run(["--list"])
end
