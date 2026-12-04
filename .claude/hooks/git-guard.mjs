// PreToolUse 훅 (Bash/PowerShell): git 규칙을 실행 전에 강제한다.
// - main/master 직접 커밋 차단 (저장소에 커밋이 하나도 없을 때의 첫 커밋은 허용)
// - 커밋 메시지에 AI 도구 서명(Co-Authored-By, Generated with) 차단
// - force push, main/master로의 push는 사용자 확인
import { execFileSync } from 'node:child_process';

const PROTECTED = ['main', 'master'];

function git(args, cwd) {
  try {
    return execFileSync('git', args, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim();
  } catch {
    return null;
  }
}

function decide(decision, reason) {
  process.stdout.write(
    JSON.stringify({
      hookSpecificOutput: { hookEventName: 'PreToolUse', permissionDecision: decision, permissionDecisionReason: reason },
    }),
  );
  process.exit(0);
}

let raw = '';
process.stdin.on('data', (c) => (raw += c));
process.stdin.on('end', () => {
  let input;
  try {
    input = JSON.parse(raw);
  } catch {
    return; // 입력을 못 읽으면 관여하지 않는다
  }
  const cmd = String(input?.tool_input?.command ?? '');
  const cwd = input?.cwd || process.cwd();
  if (!/\bgit\b/.test(cmd)) return;

  const isCommit = /\bgit\s+(?:-C\s+\S+\s+)?commit\b/.test(cmd);
  const isPush = /\bgit\s+(?:-C\s+\S+\s+)?push\b/.test(cmd);

  if (isCommit) {
    if (/co-authored-by|generated with/i.test(cmd)) {
      decide('deny', '커밋 메시지에 AI 도구 서명(Co-Authored-By / Generated with)을 넣지 않는 규칙입니다 (AGENTS.md 4. Git 규칙). 서명을 빼고 다시 커밋하세요.');
    }
    const branch = git(['symbolic-ref', '--short', 'HEAD'], cwd);
    const hasCommits = git(['rev-parse', '--verify', '--quiet', 'HEAD'], cwd) !== null;
    if (branch && PROTECTED.includes(branch) && hasCommits) {
      decide('deny', `${branch} 브랜치에 직접 커밋하지 않는 규칙입니다. branch 스킬로 작업 브랜치(<type>/<설명>)를 만든 뒤 커밋하세요.`);
    }
  }

  if (isPush) {
    if (/\s(--force(?:-with-lease)?|-f)\b|\s\+\S+/.test(cmd)) {
      decide('ask', 'force push입니다. 원격 기록을 덮어쓸 수 있어 사용자 확인이 필요합니다.');
    }
    const branch = git(['symbolic-ref', '--short', 'HEAD'], cwd);
    const targetsProtected = PROTECTED.some((b) => new RegExp(`(\\s|:)${b}(\\s|$)`).test(cmd));
    const pushesCurrent = !/\bpush\s+\S+\s+\S+/.test(cmd); // 대상 브랜치를 안 적으면 현재 브랜치를 push
    if (targetsProtected || (pushesCurrent && branch && PROTECTED.includes(branch))) {
      decide('ask', 'main/master로 직접 push합니다. PR을 거치지 않는 push라 사용자 확인이 필요합니다.');
    }
  }
});
