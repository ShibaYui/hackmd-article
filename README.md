# hackmd-article

讓 Antigravity、Claude Code 這類 AI 助理直接從專案程式碼、執行紀錄（log）或既有筆記，撰寫出兼具個人敘事口吻與實測嚴謹度的公開發表用 HackMD 技術文章（預設 `article.md`），可不依賴 `README.md` 或 `playbook.md` 獨立運作，並附 `scripts/lint.sh` 自動檢查結構與語法。

本文件對應版本 `2026-12-14`（`SKILL.md`、`template.md` 與 `scripts/lint.sh` 的最後修訂日）。完整撰寫規則見 [SKILL.md](SKILL.md)，文章骨架見 [template.md](template.md)。

## 白話版：這是什麼、怎麼用

想像你剛通宵寫完程式、跑完測試，就算還沒寫使用說明（`README.md`）或操作手冊，也想先發一篇給社群看的技術文章：開頭要留著你自己的吐槽與動機，接著馬上讓讀者看結論數據、一張總流程圖、實測畫面與踩坑故事，最後幾行就能重現。這份技能規則（skill）就像替 AI 助理訂好的寫作規範與檢查尺，直接讀你的程式碼與執行紀錄（log）產出 `article.md`，並把開場白留給你自己寫在 `_intro.txt`，不搶你的口吻。

它做的幾件事：
1. **保留作者口吻**：讀取你寫在 `_intro.txt` 的前言嵌入開頭，檢查有沒有誤包註解、專有名詞寫得精不精準。
2. **先給結論、獨立成篇**：先列核心數據（`TL;DR`），再放 1 張濃縮流程圖（`Workflow`）、重繪畫面與踩坑實錄；沒有其他說明檔也能獨立產出。
3. **查證規格與邊界**：硬體晶片、系統版號與參考來源（`Ref.`）全部實際查驗，並誠實寫出測試限制（`Limitations`）。
4. **自動檢查與發佈提醒**：寫完用 `scripts/lint.sh` 檢查格式；經 HackMD 連線工具（MCP）上傳時僅移除 YAML frontmatter、保留正文 Setext 標題並提醒替換本機圖檔。

裝好以後（見下面的「安裝」與「快速上手」），每次只要打一句：

```bash
/hackmd-article 幫這個專案寫一篇公開發表的 article.md
```

它會先查驗環境規格與專案紀錄、建立空白 `_intro.txt`，產出文章後自動檢查格式。想指定其他任務：

```bash
/hackmd-article 把 playbook.md 的實測與踩坑濃縮成技術文章    # 從長篇手冊提煉成文章
/hackmd-article 只讀程式與執行 log 產出 article_demo.md        # 自訂檔名、無手冊獨立產出
/hackmd-article 只依專案版面補上重繪畫面示意圖                 # 補做 docs/images/ 圖檔
```

它不做的事：不代寫你的個人開場白、不把每支腳本的細部流程圖全塞進文章（那是 `hackmd-playbook` 的事），也不寫給下載者看的精簡版首頁（那是 `release-readme` 的事）。要先有的東西：裝好支援 Agent Skill 的 AI 助理，以及一個已完成實作或有執行紀錄可查的專案。

## 支援平台與下載

這是純文字的 skill 目錄（`SKILL.md`、`template.md` 與 `scripts/lint.sh` 三個核心檔案），下載即可用，不需編譯。從 [GitHub repo](https://github.com/ShibaYui/hackmd-article) 取得（`git clone` 或下載 ZIP），把目錄放進或以 `ln -s` 連結至下列各 Agent Host 的 skills 目錄即可：

| Agent Host | 放置目錄 | 驗證狀態 |
|------|------|------|
| Antigravity | `~/.agents/skills/hackmd-article/` | 本版實測 |
| Claude Code | `~/.claude/skills/hackmd-article/` | 同一格式 |
| Codex CLI | `~/.codex/skills/hackmd-article/` | 同一格式 |
| Cursor | `~/.cursor/skills/hackmd-article/` | 同一格式 |
| OpenCode | `~/.config/opencode/skills/hackmd-article/` | 同一格式 |

執行 `scripts/lint.sh` 另需 `bash`（macOS 內建 3.2 即可）與 `awk`、`grep`、`sed`；Windows 請於 Git Bash 或 WSL 內執行。選配：文章包含「畫面」示意圖時需 Python 3 與無頭 Chrome / Chromium 執行專案內的產圖腳本；欲直接上傳筆記則需設定 `hackmd` MCP 伺服器。

## 校驗

沒有二進位執行檔，下載或 clone 後在 skill 目錄確認檔案齊全且檢查腳本語法正確：

```bash
# macOS / Linux
ls -l SKILL.md template.md scripts/lint.sh
head -n 3 SKILL.md
bash -n scripts/lint.sh
```

```powershell
# Windows（lint.sh 請改至 Git Bash 或 WSL 執行）
Get-ChildItem SKILL.md, template.md, scripts\lint.sh
Get-Content SKILL.md -TotalCount 3
```

## 安裝

以 Antigravity（`~/.agents/skills`）或 Claude Code（`~/.claude/skills`）為例：

```bash
# 1. 建立符號連結指向本機 skill 目錄（或直接 git clone 至目標路徑）
ln -s /path/to/hackmd-article ~/.agents/skills/hackmd-article

# 2. 確認檔案就緒
ls ~/.agents/skills/hackmd-article/SKILL.md ~/.agents/skills/hackmd-article/scripts/lint.sh
```

重啟對話後輸入 `/hackmd-article`，出現在指令清單即安裝完成。

## 快速上手

```bash
# 1. 在目標專案目錄呼叫 skill 產出文章初稿與空白 _intro.txt
/hackmd-article 從這個專案的程式碼與 log 產出 article.md

# 2. 在專案目錄的 _intro.txt 寫入你自己的開場動機與圖片，請它檢查並嵌入
/hackmd-article 檢查 _intro.txt 並嵌進 article.md

# 3. 執行 lint 確認 PASSED 後，即可貼上 HackMD 或透過 HackMD MCP 上傳
bash ~/.agents/skills/hackmd-article/scripts/lint.sh article.md
```

> [!Warning]
> **目標文章檔或 `_intro.txt` 已存在時會被更新**
>
> 嵌入前言與微調專有名詞時會同步改寫 `_intro.txt` 與目標 `.md` 檔；建議先以 `git add` / `git commit` 保留現況以便 `git diff` 對照。

## 設定檔

本 skill 不讀寫 `~/.config` 或環境變數；行為由 skill 目錄內的規則檔決定，執行時則在你的目標專案目錄讀寫前言與文章檔：

| 設定檔 | 路徑 | 用途 |
|------|------|------|
| `SKILL.md` | skill 目錄 | 獨立運作規則、`_intro.txt` 檢查項目、章節結構與 HackMD MCP 上傳規範 |
| `template.md` | skill 目錄 | 技術文章 Markdown 骨架 |
| `scripts/lint.sh` | skill 目錄 | 檢查 frontmatter、Setext 標題、`_intro.txt` 生命週期、單張 Workflow 圖、`## 畫面`、相對連結、`Ref.` 與行數 |
| `_intro.txt` | 你的專案目錄 | 作者自撰前言（初稿建為 0 byte 空白檔，勿用 HTML 註解包住；內容會嵌入 Setext 標題與 `[TOC]` 之間） |
| `article.md` | 你的專案目錄 | 產出的 HackMD 技術文章（檔名可由使用者自訂，如 `article_demo.md`） |

## 結束碼

skill 本身不是執行檔；附帶的 `scripts/lint.sh` 結束碼如下：

| 代碼 | 意義 | 常見原因 |
|------|------|------|
| 0 | `PASSED`（僅 `[ok]` 與 `[warn]`） | `[warn]` 提醒 `_intro.txt` 未建或為空、首個 `##` 非結論、mermaid 超過 1 張、圖片位置或大小超標、超過 180 行或留有待填佔位字 |
| 1 | `FAILED`（至少一個 `[ERR]`） | 缺 frontmatter／Setext 標題／`[TOC]`／`Workflow`／`Limitations`／`Ref.`／`tags`、`_intro.txt` 誤包註解或未雙向同步、標題含編號、無 mermaid 或引號不成對／誤用 `end`、`## 畫面` 圖檔異常、`Ref.` 加項目符號、相對連結指向不存在檔案、超過 250 行或含個人家目錄路徑 |
| 2 | 用法錯誤 | 未提供文章路徑參數，或指定的檔案不存在 |

## 版本紀錄

- `2026-12-14`：首版。與 `release-readme`、`hackmd-playbook` 組成三層文件分工；支援無 `README.md`／`playbook.md` 獨立運作、`_intro.txt` 空白佔位與雙向檢查嵌入、單張濃縮 `Workflow` 圖、自足重繪 `## 畫面` 規範、防死連結檢查與無項目符號 `Ref.`。
- 本 skill 無版本指令，以本節最上方日期為準；變更紀錄見 [GitHub commits](https://github.com/ShibaYui/hackmd-article/commits/main)。

## 授權

MIT License，版權所有 2026 Yu1，全文見 [LICENSE](LICENSE)。

## 回報問題

到 [GitHub Issues](https://github.com/ShibaYui/hackmd-article/issues) 回報。請附上：本文件開頭的對應版本（或 `git log -1 --format=%h`）、Agent Host 名稱與版本、作業系統、`scripts/lint.sh` 檢查文章的完整輸出，以及產出文章中不符預期的段落（請先遮蔽敏感資訊）。
