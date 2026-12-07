#!/bin/bash
# Grant Screen Recording + Accessibility to a binary on a macOS runner.
# Hosted macOS runners boot with SIP disabled, so TCC.db is writable.
set -u
BIN="${1:?usage: grant_tcc.sh /path/to/binary}"
TCC="/Library/Application Support/com.apple.TCC/TCC.db"

if [ ! -f "$TCC" ]; then
  echo "no TCC.db at $TCC"
  exit 1
fi

cols=$(sqlite3 "$TCC" "PRAGMA table_info(access);" | awk -F'|' '{print $2}' | tr '\n' ' ')
echo "TCC columns: $cols"

for svc in kTCCServiceAccessibility kTCCServiceScreenCapture; do
  if echo "$cols" | grep -q csreq; then
    sqlite3 "$TCC" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,flags,csreq,policy_id,indirect_object_identifier_type,indirect_object_identifier,indirect_object_code_identity) VALUES ('$svc','$BIN',1,2,4,1,0,NULL,NULL,0,'UNUSED',NULL);" 2>&1 | head -2
  else
    sqlite3 "$TCC" "INSERT OR REPLACE INTO access (service,client,client_type,auth_value,auth_reason,auth_version,flags) VALUES ('$svc','$BIN',1,2,4,1,0);" 2>&1 | head -2
  fi
done

killall tccd 2>/dev/null || true
sleep 1
echo "granted $(basename "$BIN")"
