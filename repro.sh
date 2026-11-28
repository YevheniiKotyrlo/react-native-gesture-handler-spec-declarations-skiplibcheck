#!/usr/bin/env bash
# Type-checks a project that only imports react-native-gesture-handler, with
# `strict` and `skipLibCheck: false`, against the named gesture-handler version.
#
#   check-declarations.sh <work-dir> <gesture-handler version> [strip-directive]
#
# `strip-directive` deletes the `@ts-expect-error` comment line above
# `NativeProps` in the installed detector spec declaration before the check, to
# show whether that directive is the only thing hiding the error.
#
# Exit status: 1 while TS2430 shows in a gesture-handler spec declaration,
# 0 when no diagnostic names a gesture-handler file, 2 when a step fails or
# gesture-handler shows another diagnostic.
set -u

readonly react_native_version=0.88.1
readonly typescript_version=7.0.2
readonly react_version=19.3.1
readonly types_react_version=19.3.3

if [[ "$#" -lt 2 || "$#" -gt 3 ]]; then
  echo "usage: $0 <work-dir> <gesture-handler version> [strip-directive]" >&2
  exit 2
fi
work_dir=$1
gesture_handler_version=$2
mode=${3:-as-published}
if [[ "${mode}" != as-published && "${mode}" != strip-directive ]]; then
  echo "unknown mode: ${mode}" >&2
  exit 2
fi

project="${work_dir}/${gesture_handler_version}-${mode}"
mkdir -p "${project}" || exit 2
cd "${project}" || exit 2

cat > package.json <<EOF
{
  "name": "gesture-handler-declarations-check",
  "private": true,
  "dependencies": {
    "react": "${react_version}",
    "react-native": "${react_native_version}",
    "react-native-gesture-handler": "${gesture_handler_version}"
  },
  "devDependencies": {
    "@types/react": "${types_react_version}",
    "typescript": "${typescript_version}"
  }
}
EOF
cat > tsconfig.json <<'EOF'
{
  "compilerOptions": {
    "strict": true,
    "skipLibCheck": false,
    "noEmit": true,
    "module": "preserve",
    "moduleResolution": "bundler",
    "jsx": "react-jsx",
    "target": "esnext",
    "lib": ["esnext"],
    "types": []
  },
  "files": ["index.ts"]
}
EOF
cat > index.ts <<'EOF'
import { GestureHandlerRootView } from 'react-native-gesture-handler';

export const Root = GestureHandlerRootView;
EOF

# `npm ci` replaces node_modules whole, so a rerun never sees an earlier
# run's stripped declaration.
install_command=install
if [[ -f package-lock.json ]]; then
  install_command=ci
fi
if ! npm "${install_command}" --no-audit --no-fund --ignore-scripts --loglevel=error > install.log 2>&1; then
  echo "step failed: npm ${install_command}"
  cat install.log
  exit 2
fi

spec=node_modules/react-native-gesture-handler/lib/typescript/specs/RNGestureHandlerDetectorNativeComponent.d.ts
if [[ ! -f "${spec}" ]]; then
  echo "step failed: ${spec} is missing"
  exit 2
fi
installed=$(node -p "require('./node_modules/react-native-gesture-handler/package.json').version") || exit 2
tsc_version=$(npx --no-install tsc --version) || exit 2
node_version=$(node --version) || exit 2
system=$(uname -s) || exit 2
echo "react-native-gesture-handler ${installed}, react-native ${react_native_version}, ${tsc_version}, node ${node_version}, ${system}"

echo "lines above NativeProps in ${spec}:"
grep -n -B3 'export interface NativeProps' "${spec}" || exit 2

if [[ "${mode}" = strip-directive ]]; then
  sed -i '/@ts-expect-error/d' "${spec}" || exit 2
  if grep -q '@ts-expect-error' "${spec}"; then
    echo "step failed: the directive is still in ${spec}"
    exit 2
  fi
  echo "deleted every @ts-expect-error line from ${spec}"
fi

npx --no-install tsc -p tsconfig.json > tsc.log 2>&1
tsc_status=$?
echo "tsc exit status: ${tsc_status}"
diagnostics=$(grep -c 'error TS' tsc.log)
echo "diagnostics in all: ${diagnostics}"

if ! grep -q '^node_modules/react-native-gesture-handler/' tsc.log; then
  if [[ "${tsc_status}" -gt 2 ]]; then
    echo "step failed: tsc ended with status ${tsc_status}"
    cat tsc.log
    exit 2
  fi
  echo "verdict: no diagnostic in react-native-gesture-handler's declarations"
  exit 0
fi
grep -A3 '^node_modules/react-native-gesture-handler/' tsc.log
if grep -q '^node_modules/react-native-gesture-handler/lib/typescript/specs/.*error TS2430' tsc.log; then
  echo "verdict: TS2430 in react-native-gesture-handler's spec declarations"
  exit 1
fi
echo "verdict: react-native-gesture-handler shows a diagnostic other than TS2430"
exit 2
