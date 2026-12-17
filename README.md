# hackathon-fantastic4

Nơi quản lý dự án của đội Fantastic4 ở Hackathon Braly 2026: game giải đố **Glow Parade: Maze Puzzle**.

## Cấu trúc

| Thư mục | Nội dung |
|---|---|
| `android/` | App Android (Kotlin) |
| `ios/` | App iOS |
| `docs/` | Tài liệu dự án |

## Quy trình nhánh

| Nhánh | Dùng để |
|---|---|
| `main` | Bản đã test ổn, dùng để phát hành. Không đẩy code thẳng vào đây. |
| `develop` | Nhánh làm việc chung của đội. |
| `feature/<tên-ngắn>` | Làm chức năng mới, ví dụ `feature/firebase-tracking` |
| `fix/<tên-ngắn>` | Sửa lỗi, ví dụ `fix/mat-tien-do` |
| `chore/<tên-ngắn>` | Việc lặt vặt: nâng phiên bản, cấu hình |

Các bước:

1. Rẽ nhánh mới từ `develop` mới nhất: `git switch develop && git pull && git switch -c feature/<tên-ngắn>`.
2. Làm xong thì đẩy nhánh lên và tạo PR (pull request: yêu cầu gộp code) **vào `develop`**.
3. Có người xem lại và đồng ý thì gộp vào `develop`.
4. Khi `develop` đã test ổn hết, tạo PR từ `develop` vào `main` để phát hành.

## Lưu ý

Repo này công khai. Không đưa lên đây số doanh thu, số liệu nội bộ, khoá bí mật hay file cấu hình Firebase (`google-services.json`, `GoogleService-Info.plist`).
