# Add your reusable home-manager modules to this directory, on their own file (https://nixos.wiki/wiki/Module).
# These should be stuff you would like to share with others, not your personal configurations.
{
  # List your module files here
  # hypridle-module = import ./hypridle.nix;
  agentic-skills = import ./agentic-skills.nix;
  llama-cpp-server = import ./llama-cpp-server.nix;
}
