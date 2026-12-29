{ myPkgs, pkgs, ... }:
{
  services.llama-cpp-server = {
    enable = true;
    package = pkgs.llama-cpp-vulkan;
    presets.sections."unsloth/Qwen4-35B-A3B-GGUF:IQ2_XXS" = {
      load-mode = "mmap";
      lazy-mode = "on";
      override-tensor = "per_layer_token_embd=CPU";
      temp = 1.0;
      top-p = 0.95;
      top-k = 20;
      min-p = 0.1;
      spec-draft-n-max = 2;
    };
  };
}
