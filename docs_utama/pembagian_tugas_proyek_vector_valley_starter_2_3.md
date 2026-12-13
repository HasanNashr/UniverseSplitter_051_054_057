# 📋 Manajemen & Pembagian Tugas Proyek: Vector Valley (Bab 4 & Bab 5)

Dokumen ini berisi rincian pembagian tugas yang menyeluruh untuk pengerjaan proyek **Starter 2 (Bab 4)** dan **Starter 3 (Bab 5)** yang meliputi pengembangan kode (*Rust/WASM, Backend, Frontend/Assets*), manajemen database, penyusunan laporan (*Jobsheet*), hingga alur kerja kolaborasi menggunakan GitHub.

---

## 👥 Pembagian Peran Utama Tim

| Anggota | Fokus Peran Utama | Cakupan Teknis & Non-Teknis |
| :--- | :--- | :--- |
| **Hasan** | **Lead Core Logic (Rust/WASM) & Git Master** | Logika matematika/algoritma di `game_wasm`, manajemen *repository* GitHub (*branching*, *pull request*, *merge*), dan dokumentasi teknis kode. |
| **Iqbal** | **Backend Server & Database Engineer** | API & *server* Rust (`server/src/main.rs`), migrasi database SQL (`migrations/`), integrasi *client-server*, serta pengujian *endpoint*. |
| **Adhiya** | **Frontend UI/UX, Assets & Jobsheet Coordinator** | Antarmuka web (`public/`), visualisasi & *sprites*, serta koordinator utama penyusunan & *formatting* dokumen `JOBSHEET_BAB4` & `JOBSHEET_BAB5`. |

---

## 🛠️ Rincian Tugas: STARTER 2 (Bab 4 - Vector Valley)

### 1. Hasan (Core WASM & Git Setup)
* **Setup & Git Workflow:**
  * Melakukan inisialisasi *repository* GitHub untuk `starter2`, mengatur `.gitignore`, dan membuat struktur *branch* (`main`, `dev`, `feature/hasan`, `feature/iqbal`, `feature/adhiya`).
  * Mengelola proses *Code Review* dan *Merge Pull Request* ke *branch* `main`.
* **Pengembangan Kode (`game_wasm/`):**
  * Mengimplementasikan dan melengkapi modul aljabar linear & vektor pada `game_wasm/src/linalg.rs`, `game_wasm/src/basis.rs`, `game_wasm/src/vector_items.rs`, dan `game_wasm/src/tower.rs`.
  * Menghubungkan seluruh modul ke `game_wasm/src/lib.rs` dan memastikan proses kompilasi ke WebAssembly (`wasm-pack`) berjalan tanpa *error*.
* **Dokumentasi & Jobsheet:**
  * Mengisi bagian penjelasan algoritma vektor/basis serta melampirkan *screenshot* kode dan hasil *build* WASM ke dalam `docs/JOBSHEET_BAB4_VECTOR_VALLEY.docx`.

### 2. Iqbal (Backend & Database)
* **Database & Migrasi (`migrations/`):**
  * Mengeksekusi dan memverifikasi skema database awal pada `migrations/01_init.sql` dan `migrations/02b_player_vectors.sql`.
* **Pengembangan Server (`server/`):**
  * Mengembangkan *handler* dan logika API pada `server/src/main.rs` untuk menyimpan dan mengambil data vektor pemain.
  * Memastikan dependensi pada `server/Cargo.toml` berjalan stabil dan terkoneksi dengan database.
* **Git & Jobsheet:**
  * Melakukan *commit* berkala pada *branch* `feature/iqbal` dengan pesan *commit* yang jelas (misal: `feat(db): setup player vectors migration`).
  * Mengisi bagian arsitektur *backend*, skema database, dan bukti *testing* API di `JOBSHEET_BAB4_VECTOR_VALLEY.docx`.

### 3. Adhiya (Frontend, Visualisasi & Koordinator Jobsheet)
* **Pengembangan Frontend & Assets (`public/` & `assets/`):**
  * Mengembangkan tampilan interaktif dan integrasi WASM pada `public/index.html`.
  * Mengimplementasikan logika pratinjau vektor pada `public/vector-preview.js`.
  * Memastikan aset *sprites* (`assets/sprites/adventurer.rgba`, `moss-monster.rgba`, `signpost.rgba`) dimuat dengan benar di kanvas.
* **Koordinasi Jobsheet & README:**
  * Memperbarui `README.md` dengan panduan instalasi dan cara menjalankan proyek `starter2`.
  * Merapikan struktur, mengambil *screenshot* tampilan UI/game yang berjalan, serta memfinalisasi dokumen `docs/JOBSHEET_BAB4_VECTOR_VALLEY.docx`.
  * Melakukan *commit* pada *branch* `feature/adhiya` dan mengunggah dokumen final.

---

## 🛠️ Rincian Tugas: STARTER 3 (Bab 5 - Markov, Weather & Battle)

### 1. Hasan (Core WASM - Markov Chain & Git Release)
* **Manajemen Git & Sinkronisasi:**
  * Membuat *branch* atau *directory* khusus untuk `starter3` di GitHub, memastikan tidak ada konflik dengan `starter2`.
  * Melakukan *final check* sebelum *deadline* pengumpulan dan membuat *Git Tag / Release* untuk Bab 4 dan Bab 5.
* **Pengembangan Kode (`game_wasm/`):**
  * Mengimplementasikan logika rantai Markov (*Markov Chain*) untuk sistem cuaca/perilaku pada `game_wasm/src/markov.rs`.
  * Mengintegrasikan logika `markov.rs` ke dalam `game_wasm/src/lib.rs` untuk mendukung mekanik *battle* dan transisi cuaca.
* **Dokumentasi & Jobsheet:**
  * Menuliskan analisis matematis matriks transisi Markov dan potongan kode inti ke dalam `docs/JOBSHEET_BAB5_VECTOR_VALLEY.docx`.

### 2. Iqbal (Backend Battle System & Database)
* **Database & Migrasi (`migrations/`):**
  * Mengelola skema database pada `migrations/01_init.sql` dan mengimplementasikan tabel/relasi baru untuk sistem cuaca dan pertarungan pada `migrations/03_weather_and_battle.sql`.
* **Pengembangan Server (`server/`):**
  * Memperbarui `server/src/main.rs` dan `server/Cargo.toml` untuk menangani *state* pertarungan (*battle*), sinkronisasi cuaca dari *server*, serta penyimpanan riwayat *battle*.
  * Melakukan *stress test* / pengujian integrasi antara *frontend*, WASM, dan *backend*.
* **Git & Jobsheet:**
  * Melakukan *commit* rutin di *branch* `feature/iqbal`.
  * Mendokumentasikan alur komunikasi *client-server* untuk fitur *battle* & cuaca di `JOBSHEET_BAB5_VECTOR_VALLEY.docx`.

### 3. Adhiya (Frontend Courtyard, Sprites & Finalisasi Jobsheet)
* **Pengembangan Frontend & Sprites (`public/`):**
  * Mengembangkan mekanik area halaman/pertarungan pada `public/courtyard.js` dan memperbarui antarmuka utama di `public/index.html`.
  * Mengelola dan mengintegrasikan seluruh aset visual baru (`.png` dan `.aseprite`): `adventurer`, `moss-monster`, `trainer`, dan `polban-sign` di dalam `public/sprites/`.
* **Koordinasi Jobsheet & Dokumentasi Akhir:**
  * Melengkapi `README.md` pada `starter3` dengan penjelasan fitur baru (Markov, Cuaca, Battle, dan *Sprites*).
  * Mengumpulkan kontribusi tulisan/screenshot dari Hasan dan Iqbal, lalu menyusunnya menjadi laporan akhir yang rapi di `docs/JOBSHEET_BAB5_VECTOR_VALLEY.docx`.

---

## 🔄 Standar Alur Kerja GitHub (Wajib Ditaati Bersama)

Agar kolaborasi berjalan mulus tanpa *merge conflict* yang merusak kode, seluruh anggota tim wajib mengikuti aturan berikut:

1. **Jangan Pernah Push Langsung ke `main`:** Semua pengerjaan dilakukan di *branch* masing-masing (`feature/hasan`, `feature/iqbal`, `feature/adhiya`).
2. **Pull Sebelum Mulai Bekerja:** Selalu jalankan `git pull origin main` sebelum memulai sesi koding baru untuk mendapatkan pembaruan terbaru dari anggota lain.
3. **Format Pesan Commit (Conventional Commits):**
   * `feat: ...` untuk penambahan fitur baru (contoh: `feat(wasm): implementasi matriks markov`)
   * `fix: ...` untuk perbaikan *bug* (contoh: `fix(server): perbaiki query migrasi battle`)
   * `docs: ...` untuk pembaruan README atau Jobsheet (contoh: `docs(jobsheet): tambah screenshot hasil bab 5`)
   * `assets: ...` untuk penambahan/perubahan *sprites* (contoh: `assets(sprites): tambah sprite trainer dan polban-sign`)
4. **Pull Request (PR) & Review:** Setelah fitur selesai diuji di lokal, buat *Pull Request* ke `main` dan informasikan di grup tim agar Hasan (atau anggota lain) dapat melakukan *review* dan *merge*.

---

## ✅ Checklist Penyelesaian Akhir (Definition of Done)

- [ ] Seluruh kode pada `starter2` (`game_wasm`, `server`, `public`, `migrations`) dapat dikompilasi dan dijalankan tanpa *error*.
- [ ] Seluruh kode pada `starter3` (`markov.rs`, `courtyard.js`, `03_weather_and_battle.sql`, dan *sprites* `.png`) berfungsi penuh.
- [ ] Riwayat *commit* di GitHub mencerminkan kontribusi aktif dari **Hasan**, **Iqbal**, dan **Adhiya**.
- [ ] File `README.md` di kedua folder sudah diperbarui sesuai kondisi akhir aplikasi.
- [ ] Dokumen `JOBSHEET_BAB4_VECTOR_VALLEY.docx` dan `JOBSHEET_BAB5_VECTOR_VALLEY.docx` sudah terisi lengkap beserta *screenshot* bukti pengerjaan dan siap dikumpulkan.