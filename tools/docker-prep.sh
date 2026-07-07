#!/usr/bin/env bash
# docker-prep.sh — prépare un build Docker HERMÉTIQUE de Broccers.
#
# Le monorepo dépend des packages SG (git deps déclarées dans les pubspec,
# redirigées vers le symlink `sg-packages/` en dev via pubspec_overrides.yaml).
# En Docker on ne veut ni SSH ni fetch git : on VENDORE la closure SG nécessaire
# dans `.sgvendor/` (déréférence du symlink) + un override container-style.
#
# Usage : bash tools/docker-prep.sh   puis   docker compose build
set -euo pipefail
cd "$(dirname "$0")/.."

# Closure SG PURE-DART dont dépendent br_core/br_server/br_cli.
# (Les packages Flutter — sg_ui, sg_responsive, sg_io, sg_analytics, sg_session —
#  ne concernent que br_web, buildé à part sur l'hôte : on ne les vendore PAS,
#  sinon `dart pub get` exigerait le SDK Flutter dans l'image.)
PKGS=(
  sg_core sg_cli sg_rbac sg_event_journal sg_derivation sg_inference
)

SRC="sg-packages/packages"
if [[ ! -e "$SRC/sg_core/pubspec.yaml" ]]; then
  echo "ERREUR : $SRC introuvable. Crée le symlink : ln -sfn /chemin/vers/sg-packages sg-packages" >&2
  exit 1
fi

echo "→ Vendoring ${#PKGS[@]} packages SG dans .sgvendor/ …"
rm -rf .sgvendor
mkdir -p .sgvendor
for p in "${PKGS[@]}"; do
  cp -rL "$SRC/$p" ".sgvendor/$p"
  # artefacts lourds/inutiles au build
  rm -rf ".sgvendor/$p/.dart_tool" ".sgvendor/$p/build" ".sgvendor/$p/.git" \
         ".sgvendor/$p/example" ".sgvendor/$p/test" 2>/dev/null || true
done

echo "→ Génération de .sgvendor/pubspec_overrides.docker.yaml …"
{
  echo "# Généré par tools/docker-prep.sh — override des git deps SG vers .sgvendor/"
  echo "dependency_overrides:"
  for p in "${PKGS[@]}"; do
    echo "  $p:"
    echo "    path: .sgvendor/$p"
  done
} > .sgvendor/pubspec_overrides.docker.yaml

echo "✓ Prêt. Taille : $(du -sh .sgvendor | cut -f1). Lance : docker compose build"
