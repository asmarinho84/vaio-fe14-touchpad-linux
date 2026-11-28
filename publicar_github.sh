#!/usr/bin/env bash
# Cria o repositório PÚBLICO na sua conta e envia o projeto.
# Uso (sem sudo), dentro da pasta do projeto:  bash publicar_github.sh
set -euo pipefail
REPO=vaio-fe14-touchpad-linux
DESC='Corrige o botao direito do touchpad no VAIO FE14 com Linux Mint: identificador do problema, instalador e guia'
erro() { echo "ERRO: $*" >&2; exit 1; }

cd "$(dirname "$(readlink -f "$0")")"
[[ $EUID -ne 0 ]] || erro "rode sem sudo."
command -v git >/dev/null && command -v gh >/dev/null || erro "instale antes: sudo apt install git gh"
[[ -f README.md && -f instalar.sh && -f identificar.py ]] || erro "pasta do projeto incompleta."
gh auth status >/dev/null 2>&1 || gh auth login --hostname github.com --git-protocol https --web
gh auth setup-git
usuario=$(gh api user --jq .login)
id=$(gh api user --jq .id)
! gh repo view "$usuario/$REPO" >/dev/null 2>&1 || erro "$usuario/$REPO já existe; nada foi enviado."

[[ -d .git ]] || git init -q
# E-mail "noreply" do GitHub, só neste projeto: seu e-mail pessoal não aparece.
git config user.name "$usuario"
git config user.email "$id+$usuario@users.noreply.github.com"
# Envia somente os arquivos do projeto, mesmo que haja outros na pasta.
git add -- README.md LICENSE .gitignore instalar.sh identificar.py publicar_github.sh docs tests .github
if ! git diff --cached --quiet; then
    git commit -q -F - <<'MSG'
Corrige touchpad com botões separados anunciado como clickpad

Identificador somente leitura, instalador reversível, documentação e testes.

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_0132C6QroXZZ6hbAFoASioro
MSG
fi
git branch -M main

echo
echo "Arquivos que ficarão PÚBLICOS em github.com/$usuario/$REPO:"
git ls-files | sed 's/^/  /'
read -r -p "Publicar? [s/N] " resposta
[[ $resposta == [sS] ]] || erro "cancelado; nada foi publicado."
gh repo create "$REPO" --public --description "$DESC" --source=. --remote=origin --push
echo "Publicado: https://github.com/$usuario/$REPO"
