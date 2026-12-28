'use strict';

// 명령 블록에 실행 위치와 복사 버튼을 붙입니다.
const places = {
  pc: '내 PC의 PowerShell에서 실행',
  server: 'HPC 서버에서 실행',
  claude: 'Claude 입력창에 입력',
};

async function copyText(text) {
  if (navigator.clipboard && window.isSecureContext) return navigator.clipboard.writeText(text);
  const area = document.createElement('textarea');
  area.value = text;
  area.style.cssText = 'position:fixed;opacity:0';
  document.body.append(area);
  area.select();
  const ok = document.execCommand('copy');
  area.remove();
  if (!ok) throw new Error('copy failed');
}

for (const pre of document.querySelectorAll('pre[data-where]')) {
  const box = document.createElement('div');
  box.className = `cmd ${pre.dataset.where}`;
  const bar = document.createElement('div');
  bar.className = 'cmd-bar';
  const place = document.createElement('span');
  place.textContent = places[pre.dataset.where];
  const button = document.createElement('button');
  button.type = 'button';
  button.textContent = '복사';
  button.setAttribute('aria-live', 'polite');
  let timer;
  button.addEventListener('click', async () => {
    try {
      await copyText(pre.textContent);
      button.textContent = '복사됨';
    } catch {
      getSelection().selectAllChildren(pre);
      button.textContent = '직접 복사';
    }
    clearTimeout(timer);
    timer = setTimeout(() => { button.textContent = '복사'; }, 2000);
  });
  bar.append(place, button);
  pre.before(box);
  box.append(bar, pre);
  pre.tabIndex = 0;
}

// 입력한 프로젝트명을 명령에 반영합니다. 잘못된 이름은 명령에 넣지 않습니다.
const form = document.getElementById('project-form');
const input = document.getElementById('project-name');
const help = document.getElementById('project-help');
const defaultHelp = help.textContent;
form.hidden = false;
form.addEventListener('submit', (event) => event.preventDefault());
function updateProject() {
  const name = input.value.trim();
  const valid = /^[A-Za-z0-9_][A-Za-z0-9_.-]*$/.test(name);
  input.setAttribute('aria-invalid', String(!valid));
  help.textContent = valid ? defaultHelp
    : '공백 없이 영문, 숫자, 밑줄(_), 하이픈(-), 점(.)만 사용하고 하이픈이나 점으로 시작하지 마세요. 명령에는 River_Study가 표시됩니다.';
  for (const el of document.querySelectorAll('.project')) el.textContent = valid ? name : 'River_Study';
}
input.addEventListener('input', updateProject);
updateProject();

// 읽고 있는 섹션을 목차에 표시합니다.
const links = [...document.querySelectorAll('nav a')];
const watcher = new IntersectionObserver((entries) => {
  for (const { isIntersecting, target } of entries) {
    const link = links.find((a) => a.hash === `#${target.id}`);
    if (isIntersecting) link.setAttribute('aria-current', 'true');
    else link.removeAttribute('aria-current');
  }
}, { rootMargin: '-20% 0px -80% 0px' });
for (const section of document.querySelectorAll('main section')) watcher.observe(section);

// 제목을 지나 스크롤하면 상단 메뉴 배경을 검게 채웁니다.
const topBar = document.querySelector('.top');
new IntersectionObserver(([entry]) => topBar.classList.toggle('solid', !entry.isIntersecting),
  { rootMargin: '-72px 0px 0px 0px' }).observe(document.querySelector('.hero h1'));
