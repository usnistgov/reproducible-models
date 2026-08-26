{
  config,
  lib,
  dream2nix,
  ...
}: {
  imports = [
    dream2nix.modules.dream2nix.mkDerivation
  ];
  deps = {nixpkgs, ...}: {
    linkFarm = nixpkgs.linkFarm;
    db_info = [
      {
        doi = "https://doi.org/10.6084/m9.figshare.6815705";
        dataset_name = "dft_2d";
        url = "https://ndownloader.figshare.com/files/38521268";
        js_tag = "d2-12-12-2022.json";
        hash = "sha256-6zjV0WwV6Lmv7vlkpH3WQ00ncPxgHCHqs1s1SsKwaRQ=";
      }
      {
        doi = "https://doi.org/10.6084/m9.figshare.6815699";
        dataset_name = "dft_3d";
        url = "https://ndownloader.figshare.com/files/38521619";
        js_tag = "jdft_3d-12-12-2022.json";
        hash = "sha256-1MZGYOnh+kXIK9iGipbsEBYhle7WljZEWXLAVVDY0NY=";
      }
      {
        doi = "https://doi.org/10.6084/m9.figshare.6815699";
        dataset_name = "cfid_3d";
        url = "https://ndownloader.figshare.com/files/29205201";
        js_tag = "cfid_3d-8-18-2021.json";
        hash = "sha256-W6dWlO2oWOx5FiJsDZotA5K3Gz8bb8N7xBu/0QAZdQI=";
      }
      {
        doi = "https://doi.org/10.6084/m9.figshare.22583677.v1";
        dataset_name = "ssub";
        url = "https://figshare.com/ndownloader/files/40084921";
        js_tag = "ssub.json";
        # hash = "sha256-nzj0MECxdPlqEiQfbFEq4aIQzKDtULrtvrKq0+Zet8g=";
        # TODO: Understand why hash changed!!!!
        # There was no edit in the history at the above doi. Does figshare do this regularly?
        hash = "sha256-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=";
      }
      {
        doi = "https://doi.org/10.6084/m9.figshare.22975787.v1";
        dataset_name = "supercon_chem";
        url = "https://figshare.com/ndownloader/files/40719260";
        js_tag = "supercon_chem.json";
        # hash = "sha256-FLdImCKhwlQHzWyDmJ38p/FCY9/mtdyfhZlpQwwJ5bc=";
        hash = "sha256-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=";
      }
      {
        doi = "https://doi.org/10.6084/m9.figshare.22976285.v1";
        dataset_name = "mag2d_chem";
        url = "https://figshare.com/ndownloader/files/40720004";
        js_tag = "mag2d_chem.json";
        # hash = "sha256-NNvMRdgRRvTyTY3fV7YJqmZbyKu8cPd18oDCgmfHLHY=";
        hash = "sha256-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=";
      }
      {
        doi = "https://doi.org/10.6084/m9.figshare.25832614.v2";
        dataset_name = "surfacedb";
        # url = "https://figshare.com/ndownloader/files/46355689";
        url = "https://figshare.com/ndownloader/articles/25832614/versions/2";
        js_tag = "surface_db_dd.json";
        # hash = "sha256-Yc5D91WJXtYogoVjGOqfvWe/OOFck6plCeFtHC8B3P4=";
        hash = "sha256-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=";
      }
      {
        doi = "https://doi.org/10.6084/m9.figshare.21713885";
        dataset_name = "snumat";
        url = "https://ndownloader.figshare.com/files/38521736";
        js_tag = "snumat.json";
        hash = "sha256-8CPLwP0CL1viKmYXjDM5+gJEkxtFIHnhYlqdos8Cacs=";
      }
      {
        doi = "https://doi.org/10.6084/m9.figshare.23000573.v3";
        dataset_name = "vacancydb";
        # TODO WTF: why did the download link change?
        # url = "https://figshare.com/ndownloader/files/40750811";
        url = "https://figshare.com/ndownloader/files/41219922";
        js_tag = "vacancydb.json";
        # hash = "sha256-C0ySp0DCiSsjs1OqwuPl1oy+kP9t+yGgpdenGFtMmmg=";
        hash = "sha256-47DEQpj8HBSa+/TImW+5JCeuQeRkm5NMpJWZG3hSuFU=";
      }
      # More can be added by filling in the following likely coppied from jarvis_tools.db.figshare.get_db_info
      # after running nix build .#jarvis-db-cache you will get an error containing the hash of the download
      # if you trust that you then replace nixpkgs.lib.fakeHash with that hash
      # {
      #   doi = "";
      #   dataset_name = "";
      #   url = "";
      #   js_tag = "";
      #   hash = nixpkgs.lib.fakeHash;
      # }
    ];
    mkJarvisDbZip = args @ {
      url,
      js_tag,
      hash,
      dataset_name,
      doi,
    }:
      with nixpkgs;
        stdenv.mkDerivation {
          name = dataset_name;
          src = fetchurl {
            inherit url hash;
          };
          dontUnpack = true;
          installPhase = ''
            mkdir -p $out
            cp $src $out/${js_tag}.zip
          '';
          passthru = args;
        };
  };
  name = "jarvis-db-cache";
  version = "0.0.1";
  mkDerivation = {
    src = config.deps.linkFarm "jarvis-db-cache_src" (builtins.map
      (info: {
        name = "${info.js_tag}.zip";
        path = "${config.deps.mkJarvisDbZip info}/${info.js_tag}.zip";
      })
      config.deps.db_info);
    dontUnpack = true;
    # Kind of fighting dream2nix here. Is it better to symlink?
    installPhase = ''
      cp -r $src $out
    '';
  };
}
