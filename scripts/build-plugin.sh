#!/usr/bin/env bash
# =============================================================================
#  Vulcan — Build del plugin Claude Code
#
#  Genera plugin/agents/*.md dai file sorgente root (Vulcan.*.agent.md), che
#  restano l'unica fonte di verità anche per install.sh. Il frontmatter segue
#  la variante "claude" di install.sh: name, description, version e, per gli
#  agenti con una voce in TOOLS, la lista tools.
#
#  Copia anche references/ in plugin/ e ne rende assoluti i percorsi nel corpo:
#  l'agente lavora nella cartella dell'utente, dove quei file non esistono.
#
#  Uso:  ./scripts/build-plugin.sh
#  Da rieseguire dopo ogni modifica a Vulcan.*.agent.md o references/.
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
AGENTS_DIR="$ROOT/plugin/agents"
REFS_DIR="$ROOT/plugin/references"

RED='\033[0;31m' GREEN='\033[0;32m' NC='\033[0m'

SRC_FILE=(
    "Vulcan.Dispatch.agent.md"
    "Vulcan.Core.agent.md"
    "Vulcan.Patterns.agent.md"
    "Vulcan.AWS.agent.md"
    "Vulcan.Azure.agent.md"
    "Vulcan.SCA.agent.md"
)
DEST_FILE=(
    "vulcan-dispatch.md"
    "vulcan-core.md"
    "vulcan-patterns.md"
    "vulcan-aws.md"
    "vulcan-azure.md"
    "vulcan-sca.md"
)
# Tools Claude Code per agente (vuoto = ereditati dall'host).
# Lista sempre esplicita: ereditando tutto, gli schemi dei server MCP
# finiscono nel contesto e vengono riletti a ogni turno.
# Dispatch non ha Agent: il tool Agent lancia in background e Dispatch chiudeva
# il turno prima del figlio, quindi sceglie il target e restituisce l'handoff.
# Gli agenti di sola lettura senza Agent nei tools ricevono delegation-mode: handoff.
TOOLS=(
    "Read, Grep, Glob"
    "Read, Edit, Write, Grep, Glob, Bash"
    "Read, Edit, Write, Grep, Glob, Bash"
    "Read, Edit, Write, Grep, Glob, Bash"
    "Read, Edit, Write, Grep, Glob, Bash"
    "Read, Grep, Glob, Bash, Agent"
)

mkdir -p "$AGENTS_DIR"
rm -f "$AGENTS_DIR"/*.md
mkdir -p "$REFS_DIR"
rm -f "$REFS_DIR"/*.md
cp "$ROOT"/references/*.md "$REFS_DIR"/

frontmatter_field() {
    awk -v field="$2" '
      BEGIN { c = 0 }
      /^---$/ { c++; if (c >= 2) exit; next }
      c == 1 {
        pattern = "^" field ":[ ]*"
        if ($0 ~ pattern) { sub(pattern, ""); gsub(/^"|"$/, ""); print; exit }
      }
    ' "$1"
}

body_of() {
    tr -d '\r' < "$1" | awk '
      BEGIN { c = 0 }
      /^---$/ && c < 2 { c++; next }
      c >= 2 { print }
    '
}

# Stesso blocco di install.sh (get_host_contract), riga "Claude Code" del TSV.
host_contract() {
    local mode_override="${1:-}"
    awk -F'\t' -v ovr="$mode_override" '$2 == "Claude Code" {
        if (ovr == "handoff") { $4 = "handoff"; $5 = "none" }
        print "## Host Capability Contract\n"
        print "- host: Claude Code"
        print "- delegation-mode: " $4
        print "- delegation-tool: " $5
        print "- host-read-capability: " $6
        print "- host-edit-capability: " $7
        print "- host-shell-capability: " $8
        print "- host-network-capability: " $9
        print "- confirmation-required: " $10
        print "- agent-write-policy: denied"
        print "- note: agent-specific frontmatter and guardrails can further restrict host capabilities\n"
    }' "$ROOT/contracts/host-capabilities.tsv"
}

build_agent() {
    local src="$ROOT/$1" dest="$AGENTS_DIR/$2" tools="$3"
    local name description version
    name=$(frontmatter_field "$src" "name")
    description=$(frontmatter_field "$src" "description")
    version=$(frontmatter_field "$src" "version")

    if [[ -z "$name" || -z "$description" ]]; then
        echo -e "${RED}✗${NC} frontmatter incompleto in $src" >&2
        return 1
    fi

    {
        echo "---"
        echo "name: ${name}"
        echo "description: \"${description}\""
        [[ -n "$version" ]] && echo "version: \"${version}\""
        [[ -n "$tools" ]] && echo "tools: ${tools}"
        echo "---"
        echo ""
        # Il contratto dichiara agent-write-policy: denied, quindi non va agli agenti che scrivono.
        if [[ -n "$tools" && "$tools" != *Write* ]]; then
            if [[ "$tools" == *Agent* ]]; then host_contract; else host_contract handoff; fi
        fi
        echo "<!-- File generato da scripts/build-plugin.sh — non modificare a mano."
        echo "     Sorgente: $1 (root). -->"
        # shellcheck disable=SC2016 # la variabile la risolve Claude Code, non la shell
        body_of "$src" | sed 's#`references/#`${CLAUDE_PLUGIN_ROOT}/references/#g'
    } > "$dest"
    echo -e "  ${GREEN}✓${NC} plugin/agents/$2 <- $1"
}

echo "Generazione agent plugin da sorgenti root..."
for i in "${!SRC_FILE[@]}"; do
    build_agent "${SRC_FILE[$i]}" "${DEST_FILE[$i]}" "${TOOLS[$i]}"
done
echo -e "${GREEN}✓${NC} Plugin generato in plugin/."
