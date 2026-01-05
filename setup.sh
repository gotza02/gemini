#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail
umask 022

# ═══════════════════════════════════════════════════════════════════
#  🚀 GEMINI MULTI-AGENT: ULTIMATE MERGE (v4.0)
#  Combines:
#   1. "Smart" Logic (Plan -> Code -> Critic -> Fix) from Local
#   2. "Full" Infrastructure (MCP, Dependencies, Aliases) from Remote
# ═══════════════════════════════════════════════════════════════════

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  🔥 กำลังติดตั้งระบบ Multi-Agent Ultimate (Merge Version)..."
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# 1. Install System Dependencies (From Remote)
echo "  📦 ตรวจสอบและติดตั้ง Dependencies..."
pkg update -y >/dev/null 2>&1 || true
for pkg in python nodejs termux-api git; do
    if ! command -v $pkg &> /dev/null; then
        echo "  - Installing $pkg..."
        pkg install -y $pkg >/dev/null 2>&1
    fi
done

# 2. Setup Directories
GEMINI_DIR="$HOME/.gemini"
HOOKS_DIR="$GEMINI_DIR/hooks"
CACHE_DIR="$GEMINI_DIR/.multiagent_cache"
SETTINGS_JSON="$GEMINI_DIR/settings.json"
SETTINGS_BAK="$GEMINI_DIR/backup_settings"
GLOBAL_CONTEXT="$GEMINI_DIR/GEMINI.md"
ORCH="$HOOKS_DIR/multiagent-orchestrator.sh"
SANDBOX_DIR="/storage/emulated/0/sandbox"

mkdir -p "$GEMINI_DIR" "$HOOKS_DIR" "$CACHE_DIR" "$SETTINGS_BAK"

# 3. Setup Storage (From Remote)
if [ ! -d "/storage/emulated/0" ]; then
    echo "  ⚠️  กรุณากด 'Allow' ในหน้าต่างที่เด้งขึ้นมาเพื่อให้สิทธิ์เข้าถึงไฟล์"
    termux-setup-storage
    sleep 3
fi
mkdir -p "$SANDBOX_DIR" 2>/dev/null || true

# -------------------------------------------------------------------
#  SCRIPT GENERATION
# -------------------------------------------------------------------

# 1. Global Context (GEMINI.md)
echo "  📝 สร้าง Global Context..."
cat > "$GLOBAL_CONTEXT" << 'CONTEXT_EOF'
# Global Instructions (GEMINI.md)

คุณคือ Agent กลาง (Chief Orchestrator) ใน Gemini CLI
- เมื่อได้รับ "MULTI_AGENT_PACKET": ให้สังเคราะห์คำตอบโดยเน้นความถูกต้องจาก Critic
- ตอบเป็นภาษาไทย เน้นโค้ดที่ใช้งานได้จริง และอ้างอิงแหล่งข้อมูล
CONTEXT_EOF

# 2. Orchestrator Hook (The "Smart" Logic + Robust Input)
echo "  🧠 สร้าง Orchestrator Script (Smart Logic + Robust Input)..."
cat > "$ORCH" << 'HOOK_EOF'
#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

if [[ "${GEMINI_MULTIAGENT_CHILD:-}" == "1" ]]; then
  printf '%s' '{}'
  exit 0
fi

# Config
DEFAULT_MODEL="gemini-3-flash-preview"
CACHE_TTL=3600 # 1 hour
LOG_FILE="$HOME/.gemini/multiagent.log"
log() { echo "[$(date '+%H:%M:%S')] $*" >> "$LOG_FILE"; }

# --- 1. Robust Input Parsing (From Remote) ---
EVENT_JSON="$(cat 2>/dev/null || echo '{}')"
export EVENT_JSON_ENV="$EVENT_JSON"
PROMPT="$(python3 -c '
import json, os
raw = os.environ.get("EVENT_JSON_ENV", "")
try:
    data = json.loads(raw) if raw.strip() else {}
except:
    data = {}

def find_prompt(obj, depth=0):
    if depth > 3: return ""
    if isinstance(obj, str) and obj.strip(): return obj.strip()
    if isinstance(obj, dict):
        for key in ["prompt", "input", "text", "userPrompt", "message"]:
            val = obj.get(key)
            if isinstance(val, str) and val.strip(): return val.strip()
        for val in obj.values():
            res = find_prompt(val, depth+1)
            if res: return res
    if isinstance(obj, list):
        for item in reversed(obj):
            res = find_prompt(item, depth+1)
            if res: return res
    return ""
print(find_prompt(data))
')"

[[ -z "$PROMPT" ]] && { printf '%s' '{}'; exit 0; }

# --- 2. Smart Caching ---
CACHE_KEY=$(echo -n "$PROMPT" | sha256sum | awk '{print $1}')
CACHE_FILE="$HOME/.gemini/.multiagent_cache/$CACHE_KEY.json"
if [[ -f "$CACHE_FILE" ]]; then
    log "🎯 Cache Hit: $CACHE_KEY"
    cat "$CACHE_FILE"
    exit 0
fi

log "🚀 Processing: ${PROMPT:0:50}..."

# --- 3. Context Gathering (From Local) ---
PWD_FILES=$(ls -F | head -n 15)
HISTORY=$(tail -n 5 "$HOME/.bash_history" 2>/dev/null || echo "No history")

# --- 4. STEP 1: PLANNING (From Local) ---
echo "[Multi-Agent] 🧠 กำลังวิเคราะห์บริบทและวางแผน..." >&2
PLAN=$(export GEMINI_MULTIAGENT_CHILD=1; yes | gemini -m "$DEFAULT_MODEL" --sandbox=false -p "
คุณคือ Chief Architect.
บริบทปัจจุบัน:
- Directory: $(pwd)
- ไฟล์ในโฟลเดอร์: $PWD_FILES
- คำสั่งล่าสุด: $HISTORY

USER REQUEST: $PROMPT

จงวางแผนงาน:
1. RESEARCHER: ต้องหาข้อมูลเทคนิคอะไรเพิ่ม?
2. CODER: ต้องเขียนโค้ดโครงสร้างอย่างไร?
3. CRITIC: จุดไหนที่เสี่ยง Bug หรือ Security?
")

# --- 5. STEP 2: PARALLEL EXECUTION (Research & Initial Code) ---
TMP_DIR="$(mktemp -d)"
trap "rm -rf '$TMP_DIR'" EXIT

run_agent() {
  local role="$1"
  local prompt="$2"
  local outfile="$3"
  (
    export GEMINI_MULTIAGENT_CHILD=1
    yes | gemini -m "$DEFAULT_MODEL" --sandbox=false --approval-mode=yolo -p "ROLE: $role\nPLAN: $PLAN\nTASK: $prompt\nUSER REQUEST: $PROMPT" > "$outfile" 2>&1
  ) &
}

echo "[Multi-Agent] ⚡ กำลังรัน Agent (รอบที่ 1)..." >&2
run_agent "RESEARCHER" "หาข้อมูลสนับสนุนและ Best Practices" "$TMP_DIR/res.txt"
run_agent "CODER" "เขียนโค้ดเวอร์ชันแรก (Draft V1)" "$TMP_DIR/code_v1.txt"
wait

# --- 6. STEP 3: CRITIC & SELF-CORRECTION LOOP (From Local) ---
echo "[Multi-Agent] 🔍 Critic กำลังตรวจสอบและสั่งแก้ไข..." >&2
CODE_V1=$(cat "$TMP_DIR/code_v1.txt")
FEEDBACK=$(export GEMINI_MULTIAGENT_CHILD=1; yes | gemini -m "$DEFAULT_MODEL" --sandbox=false -p "คุณคือ Senior Reviewer. ตรวจสอบโค้ด V1 นี้และระบุจุดที่ต้องแก้ (Bug/Logic/Security): $CODE_V1")

echo "[Multi-Agent] 🛠️ Coder กำลังปรับปรุงโค้ดให้สมบูรณ์..." >&2
FINAL_CODE=$(export GEMINI_MULTIAGENT_CHILD=1; yes | gemini -m "$DEFAULT_MODEL" --sandbox=false -p "แก้ไขโค้ด V1 ตาม Feedback ของ Reviewer ให้สมบูรณ์ที่สุด:
V1: $CODE_V1
FEEDBACK: $FEEDBACK")

# --- 7. STEP 4: FINAL JUDGE ---
echo "[Multi-Agent] ⚖️ สรุปคำตอบขั้นสุดท้าย..." >&2
RES=$(cat "$TMP_DIR/res.txt")
FINAL_OUT=$(export GEMINI_MULTIAGENT_CHILD=1; yes | gemini -m "$DEFAULT_MODEL" --sandbox=false -p "คุณคือ Judge. สรุปข้อมูลทั้งหมดเป็นคำตอบที่สมบูรณ์ที่สุด:
[RESEARCH]: $RES
[FINAL CODE]: $FINAL_CODE
[CRITIC FEEDBACK]: $FEEDBACK
ตอบเป็นภาษาไทย จัดรูปแบบ Markdown ให้สวยงาม")

# --- 8. SAVE CACHE & OUTPUT ---
PACKET="════════════════════════════════════════════════════════════════
MULTI_AGENT_PRO (Self-Corrected + MCP Ready)
════════════════════════════════════════════════════════════════
▶ CRITIC FEEDBACK:
$FEEDBACK
────────────────────────────────────────────────────────────────
▶ FINAL ANSWER:
$FINAL_OUT
════════════════════════════════════════════════════════════════"

export PACKET_ENV="$PACKET"
OUT_JSON=$(python3 -c 'import json, os; print(json.dumps({"hookSpecificOutput": {"additionalContext": os.environ.get("PACKET_ENV", "")}}, ensure_ascii=False))')
echo "$OUT_JSON" > "$CACHE_FILE"
printf '%s' "$OUT_JSON"
HOOK_EOF

chmod +x "$ORCH"

# 3. Settings JSON (Combine: Hooks + MCP)
echo "  ⚙️ อัปเดต Settings JSON (Hooks + MCP)..."
backup_file() { cp -f "$1" "$SETTINGS_BAK/" 2>/dev/null || true; }
backup_file "$SETTINGS_JSON"

python3 << PYEOF
import json, os
path = "$SETTINGS_JSON"
data = {}
if os.path.exists(path):
    try: data = json.load(open(path))
    except: pass

# Basic Config
data.setdefault("context", {})["fileName"] = ["GEMINI.md"]
data.setdefault("tools", {})["enableHooks"] = True
data.setdefault("tools", {})["sandbox"] = False
data.setdefault("experimental", {})["enableAgents"] = True

# Hooks
hooks = data.setdefault("hooks", {})
before = hooks.get("BeforeModel", [])
# Remove old hook entry if exists
before = [h for h in before if not (isinstance(h,dict) and "$ORCH" in str(h))]
# Add new hook
before.append({
    "matcher": "*",
    "hooks": [{"type": "command", "command": "$ORCH"}]
})
hooks["BeforeModel"] = before

# MCP Servers (From Remote - Powerful Tools)
data["mcpServers"] = {
    "exa": { "command": "npx", "args": ["-y", "exa-mcp-server"] },
    "brave-search": { "command": "npx", "args": ["-y", "@modelcontextprotocol/server-brave-search"] },
    "context7": { "command": "npx", "args": ["-y", "@upstash/context7-mcp"] },
    "filesystem": { 
        "command": "npx", 
        "args": ["-y", "@modelcontextprotocol/server-filesystem", "$SANDBOX_DIR", "$GEMINI_DIR"] 
    }
}

with open(path, 'w') as f: json.dump(data, f, indent=2, ensure_ascii=False)
PYEOF

# 4. Helper Scripts & Aliases (From Remote)
echo "  🛠️ สร้าง Helper Scripts..."
cat > "$GEMINI_DIR/multiagent-toggle.sh" << 'EOF'
#!/bin/bash
S="$HOME/.gemini/settings.json"
curr=$(python3 -c "import json; print(json.load(open('$S'))['tools'].get('enableHooks',False))")
new=$([ "$curr" == "True" ] && echo "False" || echo "True")
python3 -c "import json; d=json.load(open('$S')); d['tools']['enableHooks']=$new; json.dump(d,open('$S','w'),indent=2)"
echo "Multi-Agent: $new"
EOF
chmod +x "$GEMINI_DIR/multiagent-toggle.sh"

cat > "$GEMINI_DIR/multiagent-clear.sh" << 'EOF'
#!/bin/bash
rm -rf ~/.gemini/.multiagent_cache/* ~/.gemini/multiagent.log
echo "Cache cleared."
EOF
chmod +x "$GEMINI_DIR/multiagent-clear.sh"

# Add Aliases
RC="$HOME/.bashrc"
[[ -f "$HOME/.zshrc" ]] && RC="$HOME/.zshrc"
sed -i '/# Gemini-MA/d' "$RC" 2>/dev/null || true
sed -i '/alias ma-/d' "$RC" 2>/dev/null || true

cat >> "$RC" << 'EOF'

# Gemini-MA Aliases
alias ma-on='~/.gemini/multiagent-toggle.sh'
alias ma-off='~/.gemini/multiagent-toggle.sh'
alias ma-log='tail -f ~/.gemini/multiagent.log'
alias ma-clear='~/.gemini/multiagent-clear.sh'
EOF

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  ✅ ติดตั้งเสร็จสมบูรณ์! (Merged Version)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  1. พิมพ์คำสั่งนี้เพื่อโหลดการตั้งค่าใหม่:"
echo "     source ~/.bashrc"
echo ""
echo "  2. เริ่มใช้งานได้เลย:"
echo "     gemini \"เขียนสคริปต์ Python จัดการไฟล์ CSV\""
echo ""
echo "  3. ดูการทำงานของ Agent:"
echo "     ma-log"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
