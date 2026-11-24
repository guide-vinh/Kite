# Hub — agent tổng: một session Claude Code điều phối Supervisor của các project

Cách anh dùng:
1. Điền `projects.md`: mỗi project một dòng (tên session, đường dẫn, ưu tiên, hạn) và số project chạy cùng lúc.
2. Mở Supervisor của từng project với tên cố định, ví dụ `claude --name Kite` trong folder Kite
   (Kite → New AI Session sẽ làm việc này).
3. Mở agent tổng: Kite → Window → Agent tổng (ô trên cùng của project rail). Kite mở folder này và gõ
   `claude --name agent-tong --add-dir <project>…`. Không có Kite: `claude --name agent-tong --add-dir <project>`.
4. Nói với agent tổng bằng tiếng Việt: "giao Kite làm …", "tình hình sao rồi?", "Kite dừng lại".
5. Agent tổng gửi brief ngắn tới Supervisor bằng `SendMessage`; Supervisor báo lên một dòng khi xong,
   bị chặn, hoặc cần anh quyết định. Mọi quyết định push/deploy/release/nới tiêu chí/tiền là của anh.
6. Anh vẫn nói thẳng với Supervisor bất cứ lúc nào; Supervisor ghi dòng `direct: …` vào
   `docs/slp/STATUS.md` của repo và báo agent tổng, việc của agent tổng cho project đó sẽ chờ.

File:
- `CLAUDE.md` — vai trò và quy tắc của agent tổng.
- `.claude/skills/agent-tong/SKILL.md` — cách làm từng bước.
- `projects.md` — danh sách project. `ledger.md` — sổ theo dõi.

Lưu ý: hai session phải cùng permission mode, nếu khác thì tin nhắn chờ anh duyệt trong session nhận.
