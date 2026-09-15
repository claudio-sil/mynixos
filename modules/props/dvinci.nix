{ self, inputs, ... }: {
  flake.nixosModules.davinci-resolve = { pkgs, ... }: {

    # DaVinci Resolve is unfree software
    nixpkgs.config.allowUnfree = true;

    # Blackmagic periodically swaps the file served for a given
    # version/title without notice, so nixpkgs' pinned src hash for
    # davinci-resolve goes stale until someone bumps it upstream.
    # This overlay uses a local copy of package.nix with the hash the
    # build actually observed, so we don't have to wait on upstream.
    # Once nixpkgs catches up (check for a hash-bump PR/commit), this
    # override can be dropped and pkgs.davinci-resolve used directly.
    nixpkgs.overlays = [
      (final: prev: {
        davinci-resolve = final.callPackage ./_pkgs/davinci-resolve/package.nix { };
      })
    ];

    environment.systemPackages = with pkgs; [
      davinci-resolve
    ];

    # DaVinci Resolve requires specific environment tweaks to find 
    # the OpenCL/CUDA drivers on Wayland/Niri
    environment.sessionVariables = {
      # Helps with UI scaling on high-res monitors if needed
      QT_DEVICE_PIXEL_RATIO = "auto";
      # Forces DaVinci to look for the correct OpenCL/CUDA backend
      OCL_ICD_VENDORS = "/run/opengl-driver/etc/OpenCL/vendors/nvidia.icd";
    };
  };
}
