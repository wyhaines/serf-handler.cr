include SerfHandler

describe "Expects a hash code in the payload which will be queried using",
  "git-index. A \"git fetch --all && git pull\" will be executed on all",
  "matching repositories. Deployment hooks are available in order to",
  "execute arbitrary code during the deploy process. If any of the",
  "following files are found in the REPO root directory, they will be",
  "executed in the order described by their name.\n",
  ".serf-before-deploy\n",
  ".serf-after-deploy\n",
  ".serf-on-deploy-failure\n",
  ".serf-on-deploy-success\n"

on :event, "git-index-deploy" do |event|
  SerfHandler::GitIndex.run(["-q", event.payload]).each_line do |line|
    next unless match = line.match(/\A([^:]+):\s+([^|]+)\|(.*)\z/)
    _, hash, path, url = match
    next unless Dir.exists?(path)

    env = {
      "SERF_DEPLOY_PAYLOAD" => event.payload,
      "SERF_DEPLOY_HASH"    => hash,
      "SERF_DEPLOY_PATH"    => path,
      "SERF_DEPLOY_URL"     => url,
    }

    SerfHandler::GitIndex.run_hook(".serf-before-deploy", path, env)
    success = SerfHandler::GitIndex.run_in_repo("git", ["fetch", "--all"], path) &&
              SerfHandler::GitIndex.run_in_repo("git", ["pull"], path)
    SerfHandler::GitIndex.run_hook(success ? ".serf-on-deploy-success" : ".serf-on-deploy-failure", path, env)
    SerfHandler::GitIndex.run_hook(".serf-after-deploy", path, env)
  end
end
