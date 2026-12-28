# HPC-Setting
경희대 융합전공 서버 및 기타 서버 사용 시 초기 셋팅 가이드라인입니다.

`docs/`가 안내 웹사이트입니다. 빌드 과정이 없는 정적 파일이라 그대로 배포할 수 있습니다.

## GitHub Pages로 배포
1. 이 내용을 `main` 브랜치에 병합합니다.
2. 저장소의 Settings → Pages에서 Source를 **Deploy from a branch**, 브랜치를 `main`, 폴더를 `/docs`로 지정하고 저장합니다.

이후 `main`에 반영되는 변경은 자동으로 배포됩니다. 다른 호스팅을 쓸 때는 게시 폴더를 `docs`로 지정합니다.

## 로컬에서 보기
```bash
python3 -m http.server -d docs 8000
```

## 수정할 때
- 안내 문구: `docs/index.html`
- 모양과 동작: `docs/assets/style.css`, `docs/assets/main.js`
- 배포 파일: `docs/downloads/`. `install_lab.sh`와 `HPC_Guide.docx`는 `HPC_Lab_Kit.zip` 안에도 있으므로 함께 교체합니다.
