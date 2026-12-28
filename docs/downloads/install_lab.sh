#!/usr/bin/env bash
# SIC HPC lab installer · 2026-12-28 · no sudo
set -eo pipefail
umask 077
[[ ${BASH_SOURCE[0]} == "$0" ]] || { echo 'Run with bash'; return 2; }
[[ $(uname -s) == Linux && -d "$HOME" && -w "$HOME" ]] || exit 1
cd "$HOME"
work=$(mktemp -d "$HOME/.lab-stage.XXXXXXXX")
cleanup(){ rm -f -- "$work/setup_lab.sh" "$work/lab_project.sh" "$work/rules"; rmdir "$work"; }
trap cleanup EXIT
cat > "$work/setup_lab.sh" <<'LAB_EOF'
#!/usr/bin/env bash
# 경희대 SIC HPC · 연구실 개인 계정용. source 대신 bash로 실행하세요.
# bash ~/setup_lab.sh [--check | --start [프로젝트경로] | --slurm | --help]
# 선택 변수: LAB_ENV_NAME, LAB_CONDA_SH, LAB_PARTITION, LAB_NO_LOGIN=1
if [[ ${BASH_SOURCE[0]} != "$0" ]]; then echo 'bash ~/setup_lab.sh 로 실행하세요.'; return 2; fi
set -eo pipefail
umask 077
fail(){ printf '오류 | %s\n' "$*" >&2; exit 1; }
mode=${1:---install}
case "$mode" in
 --install|--check|--slurm|--start) ;;
 --help|-h) sed -n '2,4p' "$0"; exit 0 ;;
 *) fail "지원하지 않는 옵션입니다. bash $0 --help" ;;
esac
if (( $# > 1 )) && [[ $mode != --start || $# -gt 2 ]]; then fail '인자 수를 확인하세요.'; fi
[[ $(uname -s) == Linux && -d "$HOME" && -w "$HOME" ]] || fail 'Linux 서버에서 개인 홈을 확인하세요.'
name=${LAB_ENV_NAME:-lab_gis}
[[ $name =~ ^[a-zA-Z][a-zA-Z0-9_-]*$ ]] || fail '환경 이름은 영문자로 시작하고 영숫자, _, - 만 사용하세요.'
prefix="$HOME/.conda/envs/$name"
project="$HOME/projects/Lab_Test"
export PATH="$HOME/.local/bin:$PATH"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 MKL_NUM_THREADS=1
hook=${LAB_CONDA_SH:-/opt/shared/miniconda3/etc/profile.d/conda.sh}
if [[ ! -r "$hook" && -z ${LAB_CONDA_SH:-} ]] && command -v conda >/dev/null; then
 hook="$(conda info --base)/etc/profile.d/conda.sh"
fi
[[ -r "$hook" ]] || fail '공용 Conda 경로를 확인하고 LAB_CONDA_SH=/실제경로/conda.sh bash ~/setup_lab.sh 로 실행하세요.'
source "$hook"
conda --version
if [[ $mode == --install ]]; then
 mkdir -p "$HOME/.local/bin" "$HOME/.conda/envs" "$project"
 if [[ -e "$prefix" || -L "$prefix" ]]; then
  echo "기존 환경 보존 | $prefix"
 else
  echo "Python 및 공간분석 패키지 설치 | $prefix"
  CONDA_PKGS_DIRS="$HOME/.conda/pkgs" conda create -y -p "$prefix" \
    --override-channels -c conda-forge --strict-channel-priority \
    python=3.11 pip numpy pandas scipy scikit-learn statsmodels \
    gdal rasterio geopandas shapely pyproj pyogrio fiona rioxarray \
    pyarrow openpyxl pyyaml matplotlib seaborn xarray netcdf4 h5netcdf \
    h5py dask earthengine-api jupyterlab ipykernel tqdm requests
 fi
fi
[[ -f "$prefix/conda-meta/history" && -x "$prefix/bin/python" ]] || fail "환경이 없거나 불완전합니다. 기존 폴더는 보존합니다. 설치 명령 또는 LAB_ENV_NAME=lab_gis2 bash ~/setup_lab.sh 를 사용하세요."
export PYTHONNOUSERSITE=1
unset PYTHONPATH PYTHONHOME
conda activate "$prefix"
if [[ $mode == --start ]]; then
 cd -- "${2:-$project}" || fail '프로젝트 폴더 경로를 확인하세요.'
 echo "프로젝트 | $PWD"
 exec claude
fi
if [[ $mode == --slurm ]]; then
 command -v sbatch >/dev/null || fail 'Slurm 명령을 찾을 수 없습니다.'
 mkdir -p "$project/logs"
 cd "$project"
 export LAB_TEST_PREFIX="$prefix"
 sbatch -p "${LAB_PARTITION:-sichpc}" -J lab_test -n 1 -c 1 --mem=2G \
   -t 00:05:00 -o "$project/logs/test_%j.log" <<'JOB'
#!/bin/bash
set -e
hostname
"$LAB_TEST_PREFIX/bin/python" -c 'import numpy,rasterio,geopandas; print(sum(range(1,101)))'
JOB
 echo "제출 완료 | squeue -u $USER 로 조회 후 $project/logs/test_작업번호.log 에서 5050 확인"
 exit 0
fi
echo "환경 검증 | $CONDA_PREFIX"
"$prefix/bin/python" -I - <<'PY' || fail '환경 검증 실패. 기존 환경은 수정하지 않습니다. 오류 패키지를 확인하거나 LAB_ENV_NAME=lab_gis2 로 새 환경을 만드세요.'
import sys, importlib
print(sys.executable, sys.version.split()[0])
assert sys.version_info[:2] == (3,11), "Python 3.11 필요"
mods="pip numpy pandas scipy sklearn statsmodels osgeo.gdal rasterio geopandas shapely pyproj pyogrio fiona rioxarray pyarrow openpyxl yaml matplotlib seaborn xarray netCDF4 h5netcdf h5py dask ee jupyterlab ipykernel tqdm requests".split()
bad=[]
for m in mods:
    try: importlib.import_module(m)
    except Exception as e: bad.append(f"{m}: {e}")
if bad: raise SystemExit("\n".join(bad))
import numpy as np
from rasterio.io import MemoryFile
from rasterio.transform import from_origin
with MemoryFile() as f:
    with f.open(driver="GTiff",width=2,height=2,count=1,dtype="uint8",crs="EPSG:32652",transform=from_origin(500000,4100000,30,30)) as dst:
        dst.write(np.ones((2,2),dtype="uint8"),1)
    with f.open() as src:
        assert src.crs.to_epsg()==32652 and src.read(1).sum()==4
print(len(mods),"imports OK | GeoTIFF OK")
PY
"$prefix/bin/gdalinfo" --version
if [[ $mode == --install ]]; then
 if ! command -v claude >/dev/null; then
  command -v curl >/dev/null || fail 'curl을 사용할 수 없습니다.'
  echo 'Claude Code 공식 설치 프로그램 실행'
  (cd "$HOME" && curl -fsSL https://claude.ai/install.sh | bash) || fail 'Claude 설치 실패. 외부 통신 허용 여부를 확인하세요. Python 환경은 유지됩니다.'
  hash -r
 fi
fi
command -v claude || fail 'Claude Code를 찾지 못했습니다. 설치 모드로 다시 실행하세요.'
claude --version
if [[ $mode == --install ]]; then
 line='export PATH="$HOME/.local/bin:$PATH"'
 if ! grep -qxF "$line" "$HOME/.bashrc" 2>/dev/null; then
  printf '\n# Lab HPC CLI\n%s\n' "$line" >> "$HOME/.bashrc"
 fi
fi
echo '선택 도구 확인 (미설치여도 기본 환경 사용 가능)'
for cmd in git sbatch squeue sacct; do command -v "$cmd" || echo "경로 미확인 | $cmd"; done
command -v matlab || { [[ -x "$HOME/software/MATLAB/R2026a/bin/matlab" ]] && echo 'MATLAB R2026a 경로 확인' || echo 'MATLAB 경로 미확인'; }
for d in topotoolbox3/toolbox DivideTools; do
 if [[ -d "$HOME/software/geomorphology/$d" ]]; then echo "경로 확인 | $d"; else echo "경로 미확인 | $d"; fi
done
if claude auth status >/dev/null 2>&1; then
 echo 'Claude 로그인 확인'
elif [[ $mode == --install && -t 0 && ${LAB_NO_LOGIN:-0} != 1 ]]; then
 echo '본인 PC 브라우저에서 인증하세요. 인증 링크와 코드를 공유하지 마세요.'
 claude auth login || fail '로그인 미완료. 재접속 후 claude auth login 실행'
else
 echo 'Claude 로그인 미확인 | 재접속 후 claude auth login 실행'
fi
echo "기본 환경 검증 완료 | $prefix"
echo "다음 실행 | bash $0 --start"
echo '사용자 지정 환경 변수는 다음 실행에도 동일하게 지정하세요.'
LAB_EOF
cat > "$work/lab_project.sh" <<'LAB_EOF'
#!/usr/bin/env bash
# bash ~/lab_project.sh [프로젝트명] [--start]
set -euo pipefail
umask 077
die(){ echo "$*" >&2; exit 1; }
name=${1-Lab_Test}
[[ $# -le 2 && ( $# -lt 2 || $2 == --start ) ]] || die 'bash ~/lab_project.sh [프로젝트명] [--start]'
[[ -n "$name" && "$name" != [.-]* && "$name" != *[![:alnum:]_.-]* ]] || die '프로젝트명은 공백과 경로 없이 문자, 숫자, 밑줄, 하이픈, 점으로 입력하세요.'
root="$HOME/projects"
p="$root/$name"
rules="$root/CLAUDE.md"
dirs=(00_Documents 01_Raw_Data 02_Processed 03_Analysis 04_Outputs 05_Code 06_Logs 07_Backup)
for d in "$root" "$p" "${dirs[@]/#/$p/}"; do
 [[ ! -L "$d" && ( ! -e "$d" || -d "$d" ) ]] || die "기존 파일 또는 심볼릭 링크를 보존하고 중단합니다. $d"
done
mkdir -p "$root"
tmp=$(mktemp "$root/.lab_rules.XXXXXXXX")
trap 'rm -f -- "$tmp"' EXIT
cat > "$tmp" <<'RULES'
# 지형학 연구실 공통 작업 지침

## 시작과 프로젝트 관리
- 한국어로 응답한다. 현재 작업 경로와 프로젝트를 먼저 확인하고, 기존 README와 00_Documents/STATUS.md가 있으면 읽어 진행 상황을 파악한다.
- Lab_Test는 연습용이다. 실제 연구를 시작할 때는 대상 프로젝트를 확인한다. 기존 프로젝트는 원래 폴더 구성과 연구별 지침을 존중한다.
- 사용자가 새 프로젝트 생성을 요청하면 ~/projects/ 바로 아래에 독립적인 폴더를 만든다. Lab_Test 안에 중첩하지 않는다. 이름이 불분명하면 먼저 확인한다.
- 새 프로젝트는 가능하면 bash ~/lab_project.sh 프로젝트명 으로 초기화한다. 프로젝트명은 경로 없이 영문자, 숫자, 밑줄 위주로 정하고 따옴표로 감싼다. 기존 폴더와 겹치면 임의로 합치지 않는다.
- 현재 세션 내부에서 Claude를 다시 실행하지 않는다. 새 폴더가 현재 작업 범위 밖이면 사용자에게 해당 프로젝트로 전환하는 명령을 안내한다.
- 00_Documents에는 연구계획과 진행 기록, 01_Raw_Data에는 원본, 02_Processed에는 전처리 자료, 03_Analysis에는 중간 분석 결과를 둔다.
- 04_Outputs에는 최종 그림·표, 05_Code에는 코드와 배치 스크립트, 06_Logs에는 로그, 07_Backup에는 별도 보존이 필요한 사본을 둔다. 같은 디스크의 사본을 독립 백업으로 간주하지 않는다.

## 자료 보호와 계산
- 원본 자료를 삭제·수정·이동하지 않는다. 파생 자료는 다른 경로에 저장하고 기존 결과를 덮어쓰지 않도록 버전을 구분한다.
- 비밀번호, 인증 토큰, 개인키를 읽거나 기록하지 않는다. 연구자료의 외부 전송·공개는 사전 승인을 받는다.
- 현재 Python 경로와 환경을 확인한다. 공용 환경을 변경하지 않는다. 로그인 노드에서는 가벼운 확인과 편집만 한다. 대규모 연산은 Slurm으로 실행한다.
- 제출 전 기존 작업과 의존성, 파티션, 자원 요청량을 확인한다. 중복 제출을 피하고 다른 사람의 작업을 취소하지 않는다. 작업 번호와 실행 명령, 로그 경로를 기록한다.
- 제출과 완료를 구별한다. 종료 상태, 로그, 실제 산출물과 검증 결과를 확인한 후에만 성공으로 보고한다.

## 재현성과 인계
- 분석마다 입력 출처, 코드 버전, 패키지, 주요 매개변수와 난수 시드를 기록한다. 공간자료의 좌표계, 해상도, 격자 정렬, NoData와 단위를 확인한다.
- 논문용 그림은 축·단위·범례와 생성 코드를 함께 보존한다. 관측 사실, 추정, 미검증 결과를 구분하고 결과나 인용을 만들지 않는다.
- 분석 단계가 끝나거나 중단되기 전에 00_Documents/STATUS.md에 날짜, 완료 사항, 작업 번호, 산출물 경로, 미해결 문제와 다음 실행 명령을 추가한다. 읽기 전용 요청이면 파일을 변경하지 않는다.
RULES
if [[ -e "$rules" || -L "$rules" ]]; then
 [[ ! -L "$rules" && -f "$rules" ]] && cmp -s "$tmp" "$rules" || die "기존 $rules 내용이 달라 보존했습니다. 자동 설치를 중단합니다."
else
 ln -T "$tmp" "$rules" || die '규칙 파일 생성 실패'
fi
mkdir -p -- "${dirs[@]/#/$p/}"
echo "공통 규칙 확인 완료 | $rules"
echo "프로젝트 폴더 8개 확인 완료 | $p"
if [[ ${2-} == --start ]]; then exec bash "$HOME/setup_lab.sh" --start "$p"; fi
echo "실행 | bash ~/setup_lab.sh --start ~/projects/$name"
LAB_EOF

echo "[1/4] 계정 및 기존 설정 확인 | $(whoami)@$(hostname)"
for f in setup_lab.sh lab_project.sh; do
 bash -n "$work/$f"
 if [[ -L "$HOME/$f" || -e "$HOME/$f" ]]; then
  if [[ -L "$HOME/$f" || ! -f "$HOME/$f" ]] || ! cmp -s "$work/$f" "$HOME/$f"; then
   echo "중단 | 기존 $HOME/$f 보존. 두 파일을 검토한 후 다시 실행하세요." >&2
   exit 1
  fi
 fi
done
echo '[2/4] CLAUDE.md 및 Lab_Test 폴더 준비'
bash "$work/lab_project.sh"
for f in setup_lab.sh lab_project.sh; do
 if [[ ! -e "$HOME/$f" ]]; then ln -T "$work/$f" "$HOME/$f"; fi
done
echo '[3/4] Python 3.11 · GIS · Claude Code 설치 및 검사'
bash "$HOME/setup_lab.sh"
echo '[4/4] 로그인 확인'
export PATH="$HOME/.local/bin:$PATH"
if ! claude auth status >/dev/null 2>&1; then
 echo '인증 필요 | 재접속 후 claude auth login 실행'
 exit 3
fi
echo '설치 및 인증 확인 완료'
echo '시작 | bash ~/setup_lab.sh --start'
echo '새 연구 | bash ~/lab_project.sh River_Study --start'
echo '선택 사항: 계산 노드 시험 1건 제출 | bash ~/setup_lab.sh --slurm'
