# 사장님 직접 체험 — 웹VSCode에서 한 줄 설치 (winbox)

winbox 웹VSCode 통합터미널은 **관리자 권한(High integrity, UAC 비활성)** 으로 뜨는 것이 실측 확인됐습니다
→ **UAC 프롬프트 없이** 원라이너 한 줄로 바로 설치됩니다. (지금 winbox는 **미설치(클린)** 상태로 두었습니다.)

## 복붙 스텝

**1) 브라우저에서 접속**
```
http://localhost:8080
```

**2) 통합터미널 열기** — 상단 메뉴 **Terminal ▸ New Terminal** (또는 `Ctrl+``)

**3) 한 줄 설치 (복붙)**
```powershell
irm https://gitlab.com/microwiseai/ist-cli-win32/-/releases/permalink/latest/downloads/install.ps1 | iex
```
> 다운로드 → **SHA-256 자동 검증** → 설치(`C:\Program Files\IST-CLI`) → PATH 등록.
> 끝에 `installed. isesh 0.5.0` 가 보이면 성공.

**4) 새 터미널 열고 확인** (PATH 반영을 위해 새 터미널)
```cmd
isesh --version
```
> 기대: `0.5.0`

**5) 사용해보기**
```cmd
isesh --help
isesh start demo -d --cli claude --workspace C:\ist-test
isesh list
imessenger --help
```

## UAC / SmartScreen
- **winbox 웹터미널은 관리자 권한이라 UAC 프롬프트가 뜨지 않습니다** — 그냥 실행됩니다.
- (참고: 일반 PC에서는 UAC 동의창이 뜰 수 있고, 미서명 설치라 SmartScreen이 나오면
  **추가 정보 → 실행**. 이 원라이너는 HTTPS로 받아 SHA-256을 검증하고 mark-of-the-web를 지우므로
  대부분 프롬프트 없이 진행됩니다.)
- AI CLI(Claude Code, Codex)는 번들되지 않지만 설치 때 함께 깔 수 있습니다(0.7.0부터). 원라이너는 명시했을 때만 깝니다:
  `$env:IST_WITH_AI='claude,codex'; irm <install.ps1 url> | iex`. 설치 화면에서는 기본으로 체크돼 있습니다.
  따로 깔려면: `npm i -g @anthropic-ai/claude-code`

## 제거 (원상복구)
```cmd
"C:\Program Files\IST-CLI\unins000.exe" /VERYSILENT
```

---
### (개발 참고) 실측 결론
- 웹터미널 컨텍스트: `whoami=…\docker`, **IsAdmin=True**, **Mandatory Label\High Mandatory Level**.
- 근거: winbox **UAC 비활성(EnableLUA=0)** + serve-web 스케줄러 **RunLevel=Highest**(docker) →
  자식 통합터미널이 항상 full-admin 토큰. `Start-Process -Verb RunAs`가 프롬프트 없이 통과.
- 실측: 클린 상태에서 웹터미널로 위 원라이너 실행 → `ONELINER_RETURNED_OK` →
  `C:\Program Files\IST-CLI\bin\isesh.cmd` 0.5.0 설치 성공. **admin 불필요 경로/설치 변경은 불필요.**
- 재현 하네스: `scripts/owner-web-e2e.ps1` + `scripts/web-oneliner-drive.mjs`(vscode-web-driver).
