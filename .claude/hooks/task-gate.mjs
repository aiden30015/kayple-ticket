// UserPromptSubmit 훅: 매 요청마다 작업 전 판단 규칙을 컨텍스트에 주입한다.
// stdout으로 출력한 텍스트가 모델 컨텍스트에 추가된다.
let input = '';
process.stdin.on('data', (c) => (input += c));
process.stdin.on('end', () => {
  let prompt = '';
  try {
    prompt = JSON.parse(input).prompt ?? '';
  } catch {
    // 입력을 못 읽어도 규칙은 주입한다.
  }
  // 슬래시 명령(스킬 직접 호출)은 그 스킬 규칙을 따르므로 건너뛴다.
  if (prompt.trim().startsWith('/')) return;

  process.stdout.write(
    [
      '[task-gate] 작업을 시작하기 전에 AGENTS.md "4. 에이전트 작업 규칙"을 따른다.',
      '1) 난이도·중요도 등급(낮음/중간/높음)과 근거를 한 줄로 먼저 말한다.',
      '2) 중간: 구현 계획을 말하고 승인받은 뒤 진행. 높음: 계획+대안+위험을 말하고 결정할 점을 질문한 뒤 승인받고 진행.',
      '3) 애매하거나 불확실한 부분은 등급과 관계없이 가정과 선택지를 말하고 확인받는다. 추측으로 구현하지 않는다.',
      '4) 단순 질문·설명 요청은 등급 판단 없이 바로 답한다.',
      '5) 작업이 끝나면 work-report 스킬 형식으로 보고한다.',
    ].join('\n'),
  );
});
