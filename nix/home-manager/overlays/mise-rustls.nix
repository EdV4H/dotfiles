# mise を native-tls ではなく rustls (+ OS のルート証明書) でビルドし直す overlay。
#
# nixpkgs の mise は Cargo の既定機能 (native-tls) のままビルドされる。 macOS の
# native-tls は Security.framework (SecureTransport) を使っていて TLS 1.3 を話せないため、
# TLS 1.3 しか受けない相手 (aqua の GitHub attestations 検証など) で mise install が落ちる。
# 回避に MISE_AQUA_GITHUB_ATTESTATIONS=false を付けていたのを、 これで不要にする。
#
# rustls 単体 (webpki-roots 同梱) ではなく rustls-native-roots にしているのは、
# 会社端末の Netskope が HTTPS を MITM していて、 その CA が macOS のキーチェーンにしか
# 入っていないため。 native-roots なら OS の信頼ストアを読むのでそのまま通る。
#
# 機能名は mise の Cargo.toml の [features] から:
#   default = ["native-tls", "vfox/vendored-lua", "self_update"]
# self_update は nixpkgs 版では元々無効化されている (.disable-self-update) ので外す。
#
# buildRustPackage は buildFeatures 等の引数を cargoBuildFeatures 等の属性に写してから
# mkDerivation に渡すので、 overrideAttrs では写した後の cargoBuild* 側を書き換える
# (buildFeatures を overrideAttrs しても cargo には届かない)。
#
# 注意:
# - バイナリキャッシュが効かないので、 nixpkgs の mise が上がるたびに手元で Rust の
#   ビルドが走る (数分〜十数分)。
# - doCheck = false: 元の checkPhase は --all-features でテストを回すので機能を絞った
#   意味が薄く、 時間もかかるため止める。
# - nixpkgs 側で TLS バックエンドが選べるようになったり、 mise の既定が rustls に
#   変わったら、 この overlay は消してよい。
final: prev: {
  mise = prev.mise.overrideAttrs (old: {
    cargoBuildNoDefaultFeatures = true;
    cargoBuildFeatures = [
      "rustls-native-roots"
      "vfox/vendored-lua"
    ];
    doCheck = false;
  });
}
