#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

= Arsitektur Agent <bab-20>

Setiap pagi, sekitar 9.000 pemasok Lumbung seharusnya memperbarui stok dan harga mereka. Kenyataannya, banyak yang tidak sempat. Petani dan koperasi kecil sibuk di kebun dan gudang, bukan di depan dasbor. Pada awal 2025, sekitar 6% pesanan dibatalkan karena stok di aplikasi tidak sama dengan stok di gudang.

Tim Pemasok, dibantu Dimas, ingin membuat asisten yang bisa diajak bicara lewat _chat_. Pemasok cukup menulis "tomat tinggal 40 kg, cabai rawit habis", dan asisten yang mengubah datanya. Asisten itu juga diharapkan menyarankan produk yang perlu ditambah untuk minggu depan berdasarkan data penjualan.

Prototipe pertama selesai dalam tiga hari. Tim memberi LLM 14 _tool_, yaitu fungsi aplikasi yang boleh diminta model untuk dijalankan, lalu membiarkan model memutuskan sendiri langkah-langkahnya. Di demo, hasilnya mengesankan. Di uji coba dengan 40 pemasok, tiga masalah muncul di minggu pertama. Satu permintaan sederhana kadang memakai 30 langkah. Biaya per percakapan berbeda sampai 50 kali lipat. Seorang pemasok mendapati harga bawang merahnya berubah dari Rp38.000 menjadi Rp3.800 per kg.

Setelah bab ini, Anda akan bisa memilih antara _workflow_ dan _agent_, menulis _loop agent_ dengan batas yang jelas, serta merancang _tool_ dan memori. Anda juga akan bisa memakai Model Context Protocol untuk berbagi _tool_ antartim, dan menjaga _agent_ yang berjalan lama serta melakukan aksi berisiko.

== Workflow dulu, agent belakangan

Kata "_agent_" dipakai untuk banyak hal, dari satu panggilan LLM yang memanggil fungsi sampai sistem yang bekerja sendiri berjam-jam. Untuk keputusan arsitektur, pembedaan yang paling berguna datang dari tulisan Anthropic, "Building effective agents", yang membedakan dua jenis sistem.#footnote[Erik Schluntz dan Barry Zhang, "Building effective agents", Anthropic, 19 Desember 2024.]

_Workflow_ adalah sistem yang alurnya ditulis di kode. LLM mengerjakan langkah-langkah tertentu, tetapi programmer yang menentukan urutan langkahnya. _Agent_ adalah sistem yang alurnya ditentukan LLM sendiri. LLM memilih _tool_ mana yang dipanggil, kapan, dan kapan pekerjaan dianggap selesai.

_Workflow_ mudah diuji, biayanya bisa diperkirakan, dan kegagalannya mudah dilacak ke satu langkah. _Agent_ bisa menangani masalah yang langkahnya tidak bisa ditebak, tetapi biaya, latensi, dan perilakunya jauh lebih sulit diperkirakan. @gbr-20-spektrum menunjukkan keduanya sebagai satu garis.

#gambar(
  arsitektur(
    spacing: (5mm, 6mm),
    kotak((0, 0), [Satu panggilan], ket: [dengan _retrieval_ / _tool_]),
    kotak((1, 0), [_Prompt chaining_], ket: [langkah tetap]),
    kotak((2, 0), [_Routing_ & paralel], ket: [cabang tetap]),
    kotak((3, 0), [_Orchestrator-workers_], ket: [subtugas dinamis]),
    llm((4, 0), [_Agent_], ket: [alur dipilih model]),
    edge((0, 1), (4, 1), "<|-|>", stroke: 1pt + warna.aksen),
    node((0, 1.5), text(fill: warna.aksen, weight: "semibold")[Alur ditentukan kode]),
    node((4, 1.5), text(fill: warna.aksen, weight: "semibold")[Alur ditentukan model]),
  ),
  [Spektrum dari _workflow_ ke _agent_. Makin ke kanan, sistem makin fleksibel, tetapi juga makin mahal dan makin sulit diuji. Sebagian besar fitur AI Lumbung berada di sisi kiri.],
  label: <gbr-20-spektrum>,
)

Tulisan yang sama mendaftar lima pola _workflow_ yang sering dipakai. @tbl-20-pola merangkumnya bersama contoh dari Lumbung.

#figure(
  table(
    columns: (1fr, 1.6fr, 1.7fr),
    [Pola], [Cara kerja], [Contoh di Lumbung],
    [_Prompt chaining_], [Keluaran satu panggilan menjadi masukan panggilan berikutnya. Di antara langkah boleh ada pengecekan oleh kode.], [Ringkasan ulasan: ekstrak poin dari ulasan, tulis ringkasan, lalu cek panjang dan format.],
    [_Routing_], [Masukan diklasifikasi dulu, lalu dikirim ke penanganan khusus.], [Tanya Lumbung memisahkan pertanyaan kebijakan (RAG), status pesanan (_tool_), dan keluhan (petugas).],
    [Paralelisasi], [Beberapa panggilan berjalan bersamaan. Bisa membagi tugas (_sectioning_) atau mengulang tugas yang sama lalu memilih suara terbanyak (_voting_).], [Cek kebijakan konten berjalan paralel dengan pembuatan jawaban.],
    [_Orchestrator-workers_], [LLM pusat memecah tugas, membagikannya, lalu menggabungkan hasil.], [Laporan mingguan pemasok: produk yang dianalisis dipilih dari data minggu itu.],
    [_Evaluator-optimizer_], [Satu LLM menulis, LLM lain menilai dan memberi masukan, lalu diulang.], [Deskripsi produk dinilai terhadap aturan katalog sebelum tayang.],
  ),
  caption: [Lima pola _workflow_ menurut Anthropic, dengan contoh di Lumbung.],
) <tbl-20-pola>

Saran saya tegas: mulai dari kiri. Banyak masalah yang terlihat butuh _agent_ ternyata cukup diselesaikan dengan _routing_ dan dua atau tiga langkah tetap. Tanya Lumbung, misalnya, bukan _agent_. Ia _workflow_ dengan satu langkah _routing_ dan satu langkah jawaban yang boleh memanggil _tool_.

Asisten Stok berbeda. Permintaan pemasok sangat beragam: "naikkan harga semua sayur 5%", "kenapa penjualan telur turun?", "siapkan stok untuk Lebaran". Langkah untuk masing-masing tidak bisa ditulis di depan. Di sinilah _agent_ layak dipakai.

== Loop agent dan desain tool

Secara mekanis, _agent_ adalah _loop_. Orkestrator, yaitu kode aplikasi yang mengatur alurnya, mengirim riwayat percakapan dan daftar _tool_ ke LLM. Jika LLM meminta _tool_ dipanggil, orkestrator menjalankannya, menambahkan hasilnya ke riwayat, lalu memanggil LLM lagi. Jika LLM menjawab tanpa meminta _tool_, _loop_ berhenti. @gbr-20-loop menunjukkan alurnya.

#gambar(
  arsitektur(
    spacing: (13mm, 10mm),
    aktor((0, 0), [Pemasok]),
    svc((1, 0), [Orkestrator], ket: [batas langkah + token]),
    llm((2, 0), [LLM], ket: [`lumbung-sedang`]),
    svc((2, 1.5), [Eksekutor _tool_], ket: [validasi + izin]),
    store((1, 1.5), [Riwayat], ket: [pesan + hasil _tool_]),
    ext((3, 1.5), [Sistem Lumbung], ket: [Katalog, Penjualan]),
    edge((0, 0), (1, 0), "-|>"),
    edge((1, 0), (2, 0), "-|>", [kirim]),
    edge((2, 0), (2, 1.5), "-|>", [minta _tool_]),
    edge((2, 1.5), (3, 1.5), "-|>", [panggil]),
    edge((2, 1.5), (1, 1.5), "-|>", [hasil]),
    edge((1, 1.5), (1, 0), "-|>", [ulangi]),
    edge((2, 0), (0, 0), "--|>", [jawaban akhir], bend: -32deg),
  ),
  [_Loop agent_. Setiap putaran mengirim seluruh riwayat ke LLM, sehingga biaya putaran berikutnya selalu lebih besar.],
  label: <gbr-20-loop>,
)

Sebelum menulis _loop_-nya, rancang _tool_-nya dulu. _Tool_ adalah antarmuka antara model dan sistem Anda, dan kualitasnya menentukan seberapa sering model salah. Anthropic menyarankan memperlakukan deskripsi _tool_ seperti dokumentasi untuk engineer junior. Mereka juga meminjam istilah _poka-yoke_ dari manufaktur: ubah bentuk argumen sehingga kesalahan sulit dibuat.

Kasus harga bawang merah tadi adalah contohnya. _Tool_ versi pertama menerima `harga: float` dan `persen_perubahan: float` sekaligus. Model mengisi harga Rp3.800 karena membaca "38 ribu" sebagai 3,8 lalu mengalikannya dengan 1.000. Versi kedua hanya menerima `harga_baru_rupiah: int` dengan batas bawah dan atas, plus ID produk, bukan nama produk. @kode-20-tool menunjukkan pola yang sama untuk _tool_ `ubah_stok`. Lumbung mendefinisikan argumen _tool_ dengan Pydantic, sehingga skema JSON dan validasinya berasal dari satu sumber (lihat juga #bab(3)).

#figure(
  ```python
  from collections.abc import Awaitable, Callable
  from dataclasses import dataclass
  from typing import Any

  from pydantic import BaseModel, Field, ValidationError


  class ArgUbahStok(BaseModel):
      produk_id: str = Field(
          pattern=r"^PRD-\d+$",
          description="ID dari hasil cari_produk, bukan nama produk.",
      )
      stok_baru_kg: float = Field(
          ge=0, le=50_000,
          description="Stok akhir dalam kg, bukan selisih.",
      )


  @dataclass(frozen=True)
  class Alat:
      deskripsi: str
      argumen: type[BaseModel]
      fungsi: Callable[[Any, "KonteksPemasok"], Awaitable[dict[str, Any]]]
      berisiko: bool = False  # butuh persetujuan pemasok

      def spec(self, nama: str) -> ToolSpec:
          return ToolSpec(
              name=nama, description=self.deskripsi,
              parameters=self.argumen.model_json_schema(),
          )


  async def jalankan_alat(
      daftar: dict[str, Alat], call: ToolCall, ctx: "KonteksPemasok"
  ) -> dict[str, Any]:
      alat = daftar.get(call.name)
      if alat is None:
          return {"error": f"tool '{call.name}' tidak ada"}
      try:
          arg = alat.argumen.model_validate(call.arguments)
      except ValidationError as e:
          # kembalikan ke model supaya ia bisa memperbaiki argumennya
          detail = e.errors(include_url=False)
          return {"error": "argumen tidak valid", "detail": detail}
      return await alat.fungsi(arg, ctx)  # ctx membawa identitas pemasok
  ```,
  caption: [Definisi _tool_ dengan Pydantic. Argumen yang salah tidak dijalankan; pesan kesalahannya dikembalikan ke model.],
) <kode-20-tool>

Dua hal di kode itu sering terlewat. Pertama, argumen yang salah tidak membuat _loop_ berhenti. `jalankan_alat` mengembalikan pesan kesalahannya sebagai hasil _tool_, dan model biasanya memperbaikinya di putaran berikutnya. Kedua, identitas pemasok datang dari `ctx`, yang diisi dari sesi login, bukan dari argumen yang ditulis model. Model tidak bisa meminta data pemasok lain karena argumen untuk itu memang tidak ada. #bab(22) membahas prinsip ini lebih jauh.

Jumlah _tool_ juga perlu dijaga. Setiap _tool_ menambah ratusan token skema ke setiap panggilan, dan makin banyak pilihan, makin sering model salah pilih. Asisten Stok versi pertama punya 14 _tool_, termasuk `cari_produk`, `cari_produk_by_nama`, dan `lihat_produk` yang fungsinya tumpang tindih. Versi kedua hanya punya 9, dengan nama yang dimulai kata kerja dan deskripsi yang menyebut kapan _tool_ itu tidak boleh dipakai.

Sekarang _loop_-nya. @kode-20-loop memakai kontrak `LLMClient` dari #bab(18). Perhatikan tiga pengaman: batas jumlah langkah, batas token, dan deteksi panggilan yang diulang dengan argumen yang sama persis.

#figure(
  ```python
  import json


  class BatasTerlampaui(Exception):
      pass


  async def jalankan_agent(
      llm: LLMClient,
      daftar: dict[str, Alat],
      riwayat: list[Message],
      ctx: "KonteksPemasok",
      maks_langkah: int = 12,
      maks_token: int = 60_000,
  ) -> str:
      specs = [alat.spec(nama) for nama, alat in daftar.items()]
      token = 0
      sidik_lama: list[str] = []
      for _ in range(maks_langkah):
          r = await llm.generate(
              riwayat, model="lumbung-sedang", tools=specs
          )
          token += r.input_tokens + r.output_tokens
          if not r.tool_calls:
              return r.text  # model selesai
          if token > maks_token:
              raise BatasTerlampaui(f"token {token} > {maks_token}")
          calls = [c.model_dump() for c in r.tool_calls]
          isi = json.dumps({"text": r.text, "tool_calls": calls})
          riwayat.append(Message(role="assistant", content=isi))
          for call in r.tool_calls:
              arg = json.dumps(call.arguments, sort_keys=True)
              sidik = f"{call.name}:{arg}"
              if sidik_lama.count(sidik) >= 2:
                  hasil = {"error": "sudah dicoba 2 kali; ubah cara"}
              else:
                  hasil = await jalankan_alat(daftar, call, ctx)
              sidik_lama.append(sidik)
              hasil_tool = {"tool_call_id": call.id, "result": hasil}
              isi = json.dumps(hasil_tool, default=str)
              riwayat.append(Message(role="tool", content=isi))
      raise BatasTerlampaui(f"lebih dari {maks_langkah} langkah")
  ```,
  caption: [_Loop agent_ dengan batas langkah, batas token, dan deteksi pengulangan.],
) <kode-20-loop>

Kontrak `Message` milik Lumbung hanya punya `role` dan `content`. Karena itu orkestrator menyimpan permintaan _tool_ dan hasilnya sebagai JSON di `content`. Adapter vendor di model _gateway_ menerjemahkannya ke format yang diminta tiap vendor; adapter ringkas di #bab(18) sengaja tidak menampilkan bagian ini.

Saat `BatasTerlampaui` terjadi, pemanggil menangkapnya, mencatatnya di log beserta `run_id`, penanda satu _run_ atau satu kali jalannya _agent_. Lalu pemanggil membalas pemasok dengan jujur: "Saya belum bisa menyelesaikan permintaan ini. Tim kami sudah diberi tahu." Ini lebih baik daripada jawaban setengah jadi yang tampak selesai.

=== ReAct dan perencanaan

_Loop_ di atas adalah bentuk modern dari ReAct, pola yang diperkenalkan Shunyu Yao dan rekan-rekannya pada 2022.#footnote[Shunyu Yao dkk., "ReAct: Synergizing Reasoning and Acting in Language Models", arXiv:2210.03629, 2022. Dipresentasikan di ICLR 2023.] Dalam ReAct, model bergantian menulis penalaran ("stok tomat tinggal sedikit, cek penjualan 14 hari terakhir"), mengambil aksi, lalu membaca hasilnya. Penalaran membantu model memilih aksi berikutnya. Hasil aksi membantu model mengoreksi penalarannya. Dulu pola ini ditulis manual dalam _prompt_. Kini API LLM menyediakan _tool calling_ bawaan, yaitu format resmi untuk meminta _tool_ dan mengirim hasilnya, sehingga yang tersisa adalah _loop_-nya.

Untuk tugas yang panjang, Lumbung menambahkan langkah perencanaan. Sebelum _loop_ dimulai, orkestrator meminta model menulis rencana sebagai keluaran terstruktur: daftar langkah, _tool_ yang akan dipakai, dan perkiraan dampaknya. Rencana ini punya dua kegunaan. Pemasok bisa melihat dan menyetujuinya sebelum apa pun berubah. Tim juga bisa membandingkan rencana dengan langkah yang benar-benar dijalankan saat menyelidiki masalah.

Harganya, rencana yang terlalu kaku membuat _agent_ sulit menyesuaikan diri saat hasil _tool_ tidak sesuai dugaan. Karena itu model boleh merevisi rencana, tetapi setiap revisi dicatat.

== Memori

Seperti dibahas di #bab(18), LLM tidak mengingat apa pun di antara dua panggilan. Semua yang "diingat" _agent_ adalah teks yang Anda kirim ulang setiap kali. Merancang memori berarti memutuskan teks apa yang dikirim, dari mana asalnya, dan kapan dibuang.

Ada tiga jenis memori yang dipakai Asisten Stok:

- Memori jangka pendek adalah riwayat percakapan dan hasil _tool_ dalam satu sesi. Isinya langsung masuk jendela konteks.
- Memori jangka panjang adalah fakta tentang pemasok yang disimpan di basis data dan dipakai lintas sesi. Contohnya "gudang tutup setiap Minggu" atau "stok cabai selalu dicatat dalam karung 20 kg".
- Ringkasan adalah versi padat dari riwayat panjang, dibuat model kecil saat riwayat melewati batas tertentu.

Memori jangka pendek punya biaya yang naik cepat. Setiap putaran mengirim ulang seluruh riwayat, sehingga putaran ke-10 membayar token dari sembilan putaran sebelumnya. @gbr-20-token menunjukkan akibatnya.

#gambar(
  grafik(
    xlabel: [Langkah ke-],
    ylabel: [Token masukan kumulatif (ribu)],
    legend: (position: top + left),
    lq.plot((1, 5, 10, 15, 20), (3, 21, 57, 108, 174), mark: "o", label: [Riwayat penuh]),
    lq.plot((1, 5, 10, 15, 20), (3, 21, 46, 71, 96), mark: "s", label: [Diringkas setiap 5 langkah]),
  ),
  [Token masukan kumulatif satu _run_. Asumsi: _prompt_ sistem dan skema _tool_ 3.000 token, setiap langkah menambah 600 token. #ilustratif],
  label: <gbr-20-token>,
)

Pada 20 langkah, riwayat penuh membayar 174.000 token masukan, hampir dua kali lipat versi yang diringkas. Biaya bukan satu-satunya masalah. Seperti disebut di #bab(18), LLM paling baik memakai informasi di awal dan akhir konteks, dan sering melewatkan informasi di tengah.#footnote[Nelson F. Liu dkk., "Lost in the Middle: How Language Models Use Long Contexts", arXiv:2307.03172, 2023.] Riwayat yang panjang membuat instruksi penting tenggelam di tengah.

Lumbung memakai dua teknik. Pertama, setiap _tool_ memangkas hasilnya sebelum masuk riwayat: _tool_ penjualan mengembalikan ringkasan per minggu, bukan 2.000 baris transaksi. Kedua, setiap lima langkah, model kecil meringkas langkah-langkah lama menjadi sekitar 800 token, sementara tiga langkah terakhir tetap utuh.

Memori jangka panjang butuh aturan yang lebih ketat, karena kesalahannya bertahan lama. Jika _agent_ salah mencatat "pemasok ini tidak menjual telur", kesalahan itu ikut ke semua sesi berikutnya. Lumbung menyimpan setiap fakta bersama sumbernya (percakapan mana, tanggal berapa) dan menampilkan daftar fakta itu di halaman pengaturan pemasok. Pemasok bisa menghapus fakta yang salah. Sistem menghapus otomatis fakta yang tidak dipakai selama 90 hari.

Fakta baru tidak ditulis diam-diam. _Agent_ punya _tool_ `catat_fakta` yang hasilnya ditampilkan ke pemasok ("Saya akan ingat bahwa gudang Anda tutup setiap Minggu"). Untuk mengambil fakta, Lumbung tidak memakai pencarian vektor. Rata-rata satu pemasok hanya punya 15 fakta, jadi orkestrator memuat semuanya ke _prompt_ sistem di awal sesi. Pencarian vektor baru layak jika jumlah fakta per pengguna mencapai ratusan.

== Multi-agent: kapan layak

Saat _agent_ mulai punya banyak _tool_, godaan berikutnya adalah memecahnya menjadi beberapa _agent_. Pola yang paling umum adalah _supervisor_: satu _agent_ pusat memecah tugas dan membagikannya ke _agent_ spesialis, masing-masing dengan _tool_ dan _prompt_ sendiri. @gbr-20-multi menunjukkan versi yang pernah dicoba Lumbung.

#gambar(
  arsitektur(
    spacing: (10mm, 8mm),
    aktor((1, 0), [Pemasok]),
    llm((1, 1), [_Supervisor_], ket: [memecah dan menggabung]),
    llm((0, 2.2), [_Agent_ analis], ket: [tren penjualan]),
    llm((1, 2.2), [_Agent_ harga], ket: [harga pasar]),
    llm((2, 2.2), [_Agent_ stok], ket: [ubah stok]),
    store((0, 3.4), [Data penjualan]),
    ext((1, 3.4), [Harga pasar], ket: [sumber eksternal]),
    svc((2, 3.4), [Katalog]),
    edge((1, 0), (1, 1), "-|>"),
    edge((1, 1), (0, 2.2), "<|-|>"),
    edge((1, 1), (1, 2.2), "<|-|>"),
    edge((1, 1), (2, 2.2), "<|-|>"),
    edge((0, 2.2), (0, 3.4), "-|>"),
    edge((1, 2.2), (1, 3.4), "-|>"),
    edge((2, 2.2), (2, 3.4), "-|>"),
  ),
  [Pola _supervisor_ yang dicoba untuk Asisten Stok. Setiap panah dua arah adalah satu percakapan LLM tersendiri, dengan konteksnya sendiri.],
  label: <gbr-20-multi>,
)

Hasilnya mengecewakan. Biaya per permintaan naik sekitar 3,5 kali lipat, karena setiap _agent_ spesialis butuh konteks sendiri dan _supervisor_ harus membaca semua hasilnya. Kualitas tidak naik. Masalah terbesar: _agent_ harga dan _agent_ stok sering butuh informasi yang sama, misalnya rencana promo pemasok, tetapi tidak saling melihat konteks.

Pengalaman ini sejalan dengan laporan Anthropic tentang sistem riset multi-_agent_ mereka. Menurut pengukuran itu, _agent_ memakai sekitar 4 kali token percakapan biasa, dan sistem multi-_agent_ sekitar 15 kali.#footnote[Jeremy Hadfield dkk., "How we built our multi-agent research system", Anthropic, 13 Juni 2025.] Mereka juga menulis bahwa pekerjaan yang membutuhkan konteks bersama, atau yang punya banyak ketergantungan antar-_agent_, belum cocok untuk multi-_agent_. Riset terbuka cocok karena bisa dipecah menjadi pencarian paralel yang tidak saling bergantung.

#tradeoff(judul: [Satu agent dengan banyak tool, atau banyak agent?])[
  Pecah menjadi beberapa _agent_ hanya dalam dua keadaan: subtugasnya benar-benar bisa berjalan paralel tanpa konteks bersama, atau satu _agent_ sudah punya terlalu banyak _tool_ sampai model sering salah pilih. Lumbung kembali ke satu _agent_ dengan 9 _tool_ yang dirancang ulang. Untuk analisis yang memang paralel, misalnya menilai 30 produk sekaligus, mereka memakai paralelisasi biasa di kode: 30 panggilan model kecil, lalu satu panggilan untuk menggabungkan.
]

== Model Context Protocol

Pada pertengahan 2025, tiga tim di Lumbung sedang membangun fitur AI yang butuh data katalog: Asisten Stok, Tanya Lumbung, dan alat internal tim Dukungan Pelanggan. Ketiganya menulis _tool_ `cari_produk` sendiri-sendiri, dengan skema dan aturan akses yang sedikit berbeda. Saat tim Katalog mengubah format ID produk, ketiga _tool_ itu rusak di minggu yang sama.

Masalah ini bukan khas Lumbung. Tanpa standar, setiap aplikasi AI menulis integrasi sendiri ke setiap sumber data. Model Context Protocol (MCP), yang diperkenalkan Anthropic pada November 2024, adalah protokol terbuka untuk merapikan hal ini. Satu sumber data cukup menyediakan satu server MCP, dan aplikasi AI mana pun yang mendukung MCP bisa memakainya.

MCP punya tiga peran. _Host_ adalah aplikasi AI, misalnya _backend_ Asisten Stok atau IDE seorang engineer. Di dalam _host_ ada satu atau lebih _client_, masing-masing terhubung ke satu server. Server menyediakan kemampuan dalam tiga bentuk: _tools_ (fungsi yang bisa dipanggil model), _resources_ (data yang bisa dibaca sebagai konteks), dan _prompts_ (_template_ pesan yang bisa dipilih pengguna).

Pesan MCP memakai format JSON-RPC 2.0. Ada dua cara pengiriman (_transport_) standar: stdio untuk server lokal yang dijalankan _host_ sebagai _subprocess_, dan Streamable HTTP untuk server jarak jauh. @gbr-20-mcp menunjukkan susunannya di Lumbung.

#gambar(
  arsitektur(
    spacing: (14mm, 9mm),
    svc((0, 0), [_Client_ MCP]),
    svc((1, 0), [Orkestrator], ket: [Asisten Stok]),
    svc((2, 0), [_Client_ MCP]),
    svc((0, 1.4), [Server katalog], ket: [milik tim Katalog]),
    llm((1, 1.4), [LLM], ket: [via _gateway_]),
    svc((2, 1.4), [Server penjualan], ket: [milik tim Pesanan]),
    store((0, 2.6), [DB Katalog]),
    store((2, 2.6), [DB Pesanan]),
    edge((1, 0), (0, 0), "-|>"),
    edge((1, 0), (2, 0), "-|>"),
    edge((1, 0), (1, 1.4), "<|-|>"),
    edge((0, 0), (0, 1.4), "<|-|>", [JSON-RPC], label-side: left, label-pos: 0.72),
    edge((2, 0), (2, 1.4), "<|-|>", [JSON-RPC], label-pos: 0.72),
    edge((0, 1.4), (0, 2.6), "-|>"),
    edge((2, 1.4), (2, 2.6), "-|>"),
    zona(((0, 0), (1, 0), (2, 0)), [_Host_: aplikasi Asisten Stok], warna-garis: rgb("#2f6db3")),
  ),
  [Arsitektur MCP di Lumbung. Satu _client_ untuk satu server. Server dimiliki tim pemilik datanya, bukan tim yang membangun fitur AI. LLM tidak bicara langsung dengan server MCP; orkestrator yang menjalankan panggilan _tool_.],
  label: <gbr-20-mcp>,
)

Keputusan arsitektur terpenting di sini adalah kepemilikan. Lumbung menetapkan bahwa server MCP untuk sebuah _bounded context_ menjadi milik tim pemilik datanya. Tim Katalog memiliki server katalog, sama seperti mereka memiliki API Katalog. Ini Hukum Conway dari #bab(1) yang diarahkan dengan sengaja: _tool_ AI mengikuti batas tim, bukan batas fitur. @kode-20-mcp menunjukkan sebagian server katalog.

#figure(
  ```python
  from mcp.server import MCPServer
  from mcp.types import ToolAnnotations

  mcp = MCPServer("katalog-lumbung")


  hanya_baca = ToolAnnotations(read_only_hint=True, open_world_hint=False)


  @mcp.tool(annotations=hanya_baca)
  async def lihat_stok(produk_id: str) -> dict[str, str | float | int]:
      """Stok dan harga terkini. Contoh produk_id: 'PRD-12345'."""
      pemasok_id = pemasok_dari_token()  # dari token OAuth, bukan argumen
      p = await repo.ambil(produk_id, pemasok_id=pemasok_id)
      return {"produk_id": p.id, "stok_kg": p.stok_kg, "harga": p.harga}


  @mcp.resource("katalog://kebijakan/harga", mime_type="text/markdown")
  def kebijakan_harga() -> str:
      """Aturan perubahan harga untuk pemasok."""
      return baca_dokumen("kebijakan-harga.md")


  if __name__ == "__main__":
      mcp.run(transport="streamable-http", port=8080)
  ```,
  caption: [Server MCP katalog memakai SDK Python resmi. Nama fungsi menjadi nama _tool_, _docstring_ menjadi deskripsinya.],
) <kode-20-mcp>

Kode ini memakai SDK Python MCP versi 2. Di versi 1, kelas `MCPServer` bernama `FastMCP` dan diimpor dari `mcp.server.fastmcp`. Spesifikasi MCP sendiri diberi versi berupa tanggal, dan beberapa detailnya berubah antarversi. Catat versi yang Anda pakai di ADR, dan cek dokumentasi resmi sebelum menulis integrasi.

#catatan[
  Anotasi seperti `read_only_hint` hanyalah petunjuk. Spesifikasi MCP sendiri menyatakan bahwa _client_ tidak boleh mengambil keputusan berdasarkan anotasi dari server yang tidak dipercaya. Di Lumbung, konfigurasi _host_ yang menentukan _tool_ mana yang butuh persetujuan, bukan anotasi dari server.
]

Server MCP jarak jauh adalah _endpoint_ jaringan seperti API lain, sehingga butuh autentikasi. Spesifikasi MCP mendefinisikan kerangka otorisasi berbasis OAuth untuk _transport_ HTTP. Server katalog Lumbung hanya menerima token yang mewakili satu pemasok, lalu menyaring semua data berdasarkan token itu. Server MCP buatan pihak ketiga butuh kehati-hatian lebih. Deskripsi _tool_-nya ikut masuk ke _prompt_ Anda, sehingga deskripsi yang jahat bisa menyisipkan instruksi. #bab(22) membahas risiko ini sebagai bagian dari rantai pasok aplikasi LLM.

MCP tidak menggantikan API biasa. Server katalog memanggil logika yang sama dengan API Katalog. Bedanya hanya bentuk yang lebih cocok untuk model: deskripsi yang lebih panjang, hasil yang lebih ringkas, dan pesan kesalahan yang bisa dipahami model. Untuk _tool_ yang hanya dipakai satu aplikasi, fungsi Python biasa seperti di @kode-20-tool tetap pilihan yang paling sederhana.

== Agent yang berjalan lama dan butuh persetujuan

Setiap Senin pagi, Asisten Stok membuat rencana stok mingguan untuk 1.200 pemasok yang ikut program. Satu _run_ berisi 20 sampai 40 panggilan _tool_ dan berjalan 4 sampai 9 menit. Pada pekan ketiga program itu, Bagas merilis versi baru _service_ Asisten Stok pukul 07.30. Kubernetes mematikan Pod lama, dan 86 _run_ yang sedang berjalan hilang begitu saja. Saat tim menjalankannya ulang, 11 di antaranya mengubah stok dua kali.

Masalahnya: keadaan _agent_ hanya ada di memori proses. Solusinya disebut _durable execution_, yaitu menyimpan hasil setiap langkah ke penyimpanan yang tahan lama. Dengan begitu, _run_ yang terputus bisa dilanjutkan dari langkah terakhir, bukan diulang dari awal. @kode-20-durable menunjukkan versi sederhana yang dipakai Lumbung.

#figure(
  ```python
  import hashlib

  from pydantic import BaseModel
  from sqlalchemy.dialects.postgresql import JSONB
  from sqlalchemy.ext.asyncio import AsyncSession
  from sqlalchemy.orm import Mapped, mapped_column


  class LangkahAgent(Base):
      __tablename__ = "langkah_agent"
      run_id: Mapped[str] = mapped_column(primary_key=True)
      urutan: Mapped[int] = mapped_column(primary_key=True)
      jenis: Mapped[str]  # "llm" atau "tool"
      isi: Mapped[dict[str, Any]] = mapped_column(JSONB)


  async def langkah_tahan_gagal(
      sesi: AsyncSession, run_id: str, urutan: int, jenis: str,
      kerjakan: Callable[[], Awaitable[dict[str, Any]]],
  ) -> dict[str, Any]:
      """Jalankan satu langkah sekali saja; jika tercatat, pakai itu."""
      lama = await sesi.get(LangkahAgent, (run_id, urutan))
      if lama is not None:
          return lama.isi  # run dilanjutkan: jangan ulangi efeknya
      hasil = await kerjakan()
      sesi.add(LangkahAgent(
          run_id=run_id, urutan=urutan, jenis=jenis, isi=hasil
      ))
      await sesi.commit()
      return hasil


  def kunci_idempotensi(
      run_id: str, pemasok_id: str, nama_tool: str, arg: BaseModel
  ) -> str:
      """Dari niat bisnis, bukan nomor langkah: aksi sama, kunci sama."""
      niat = f"{run_id}|{pemasok_id}|{nama_tool}|{arg.model_dump_json()}"
      return hashlib.sha256(niat.encode()).hexdigest()
  ```,
  caption: [Mencatat setiap langkah _agent_, baik respons LLM maupun hasil _tool_, dan membuat kunci idempotensi dari niat bisnis.],
) <kode-20-durable>

Ada dua detail penting di kode itu. Pertama, fungsi itu mencatat respons LLM, bukan hanya hasil _tool_. LLM tidak deterministik. Jika orkestrator menjalankan ulang langkah LLM setelah gagal, model bisa memilih _tool_ yang berbeda, dan sisa riwayat tidak lagi cocok. Kedua, proses bisa mati tepat setelah _tool_ berjalan tetapi sebelum hasilnya tersimpan. Karena itu setiap _tool_ yang mengubah data mengirim kunci idempotensi, dan _service_ Katalog tidak mengubah data dua kali untuk kunci yang sama (#bab(10)). Kunci itu dibuat dari niat bisnis: _run_, pemasok, nama _tool_, dan argumen yang sudah dinormalkan Pydantic. Nomor langkah tidak cukup. Jika model meminta aksi yang sama dua kali, kunci `run_id:urutan` menganggapnya dua aksi berbeda, karena setiap permintaan mendapat nomor baru. Harganya, aksi yang sama persis tidak bisa dijalankan dua kali dalam satu _run_. Untuk `ubah_stok`, yang argumennya berisi stok akhir, itu memang yang diinginkan.

Anda tidak harus menulis semuanya sendiri. Mesin _durable execution_ seperti Temporal, atau fitur _checkpoint_ di _framework agent_ seperti LangGraph, menyediakan mekanisme serupa. Lumbung memulai dengan tabel di atas karena hanya butuh dua hal: melanjutkan _run_ dan menunggu persetujuan.

=== Persetujuan manusia untuk aksi berisiko

Kebutuhan kedua itu muncul dari kasus bawang merah. Tidak semua aksi _agent_ sama risikonya, sehingga Lumbung membaginya menjadi tiga kelas:

- Membaca data. Langsung dijalankan.
- Perubahan kecil yang mudah dibatalkan, misalnya stok yang berubah kurang dari 50%. Langsung dijalankan dan dicatat.
- Perubahan harga dan perubahan stok besar. Butuh persetujuan pemasok.

Kode yang menentukan kelas ini, bukan model. _Tool_ pengubah harga ditandai `berisiko=True` di konfigurasinya (@kode-20-tool), dan eksekutor mengecek batas 50% untuk stok sebelum menjalankan _tool_. Model tidak bisa melewati persetujuan dengan memilih kata yang berbeda.

Persetujuan bisa datang beberapa jam kemudian. Karena itu _run_ tidak boleh menunggu dengan proses yang tetap hidup. Orkestrator menyimpan _run_ lalu menghentikan prosesnya, dan persetujuan pemasok memicu kelanjutannya. @gbr-20-hitl menunjukkan urutannya. Pola ini disebut _human-in-the-loop_.

#gambar(
  urutan(
    ("Pemasok", "Agent", "LLM", "Persetujuan", "Katalog"),
    (
      ("Pemasok", "Agent", "atur harga pekan ini"),
      ("Agent", "LLM", "riwayat + tool"),
      ("LLM", "Agent", "ubah_harga(PRD-881)", "balas"),
      ("Agent", "Persetujuan", "simpan usulan + state"),
      ("Persetujuan", "Pemasok", "12.000 → 14.000?", "balas"),
      ("Pemasok", "Persetujuan", "setuju (3 jam kemudian)"),
      ("Persetujuan", "Agent", "lanjutkan run"),
      ("Agent", "Katalog", "ubah_harga + kunci"),
      ("Katalog", "Agent", "berhasil", "balas"),
      ("Agent", "Pemasok", "ringkasan perubahan", "balas"),
    ),
    lebar-kolom: 26mm,
  ),
  [Persetujuan pemasok sebelum perubahan harga. Di antara langkah 5 dan 6 tidak ada proses yang menunggu; _run_ tersimpan di basis data.],
  label: <gbr-20-hitl>,
)

Layar persetujuan menampilkan nilai sebelum dan sesudah yang diambil langsung dari basis data dan dari argumen _tool_, bukan ringkasan buatan LLM. Ringkasan dari LLM bisa saja salah, dan persetujuan atas ringkasan yang salah tidak melindungi apa pun. Persetujuan juga punya batas waktu 24 jam. Usulan yang kedaluwarsa dibatalkan, karena harga pasar sudah bisa berubah.

Jika pemasok menolak, orkestrator mengirim penolakan itu ke model sebagai hasil _tool_, lengkap dengan alasan yang ditulis pemasok. Model lalu bisa bertanya atau mengusulkan hal lain. Orkestrator mencatat setiap persetujuan dan penolakan beserta siapa, kapan, dan nilai yang disetujui. Catatan ini berguna saat ada sengketa harga dengan pembeli.

== Cara agent gagal di produksi

_Agent_ gagal dengan cara yang berbeda dari _service_ biasa. Jarang ada _exception_ atau HTTP 500. Yang lebih sering terjadi: _agent_ tetap berjalan, tetap menghabiskan uang, dan menghasilkan sesuatu yang terlihat masuk akal tetapi salah.

#insiden(judul: [Tomat ceri dan 61 panggilan])[
  Pada minggu kedua uji coba, satu _run_ Asisten Stok memanggil `cari_produk` sebanyak 61 kali. Pemasok menulis "tomat ceri", sedangkan katalog menyimpannya sebagai "tomat cherry". Setiap pencarian kosong, dan model mencoba variasi ejaan lain tanpa henti. Versi awal belum punya batas langkah. _Run_ itu baru berhenti saat jendela konteks penuh, dengan biaya sekitar 40 kali rata-rata.

  Tim memperbaiki tiga hal. Batas langkah dan token seperti di @kode-20-loop. `cari_produk` kini memakai pencarian _hybrid_ dari #bab(19), sehingga ejaan yang mirip tetap ditemukan. Hasil kosong kini membawa saran: "tidak ditemukan; minta pemasok memilih dari daftar produknya".
]

Dari insiden itu dan beberapa kejadian lain, Lumbung memantau empat sinyal untuk setiap _run_:

1. Jumlah langkah dan token per _run_. Alert dikirim jika p95 naik lebih dari 30% dari minggu sebelumnya. Kenaikan seperti ini biasanya berarti ada _tool_ yang mulai mengembalikan hasil yang membingungkan model.
2. Rasio argumen tidak valid per _tool_. Rasio di atas 5% berarti deskripsi atau skema _tool_ itu perlu diperbaiki.
3. Rasio _run_ yang berakhir karena batas. Angka ini harus mendekati nol. Jika tidak, batasnya terlalu ketat atau _agent_-nya sering tersesat.
4. Biaya harian per pemasok, dengan batas keras. Asisten Stok mengalihkan pemasok yang melewatinya ke formulir biasa sampai esok hari.

Semua sinyal ini datang dari _trace_ yang mencatat setiap langkah: _prompt_, respons, _tool_ yang dipanggil, argumennya, dan hasilnya. Tanpa _trace_ itu, menyelidiki _agent_ yang salah sama dengan menebak. #bab(21) membahas cara membangun _tracing_ dan evaluasi untuk komponen seperti ini. Untuk biaya, #bab(23) membahas anggaran token secara rinci.

Setelah enam bulan, 70% permintaan pemasok ternyata hanya tiga jenis: memperbarui stok, melihat penjualan, dan mengubah harga. Kini langkah _routing_ mengirim ketiga jenis itu ke _workflow_ biasa dan hanya meneruskan permintaan lain ke _agent_. Biaya rata-rata turun 55%, dan jumlah keluhan pemasok ikut turun. _Agent_ tetap ada, tetapi menangani bagian yang memang butuh fleksibilitasnya.

=== Menguji agent

Sinyal produksi baru terlihat setelah rilis. Karena itu Lumbung juga menguji _agent_ di dua tingkat sebelum rilis.

Tingkat pertama adalah tes unit biasa untuk _loop_-nya. Tes ini memakai `LLMClient` palsu yang mengembalikan respons yang sudah ditulis di tes: panggil `cari_produk` tiga kali dengan argumen sama, kirim argumen yang melanggar skema, atau tidak pernah berhenti. Tes memastikan deteksi pengulangan, validasi, dan batas langkah bekerja. Tes seperti ini deterministik, cepat, dan tidak memakai token.

Tingkat kedua adalah skenario dengan model sungguhan di basis data _sandbox_. Ada 60 skenario, misalnya "pemasok minta stok semua sayur daun jadi nol karena banjir". Tes menilai keadaan akhir basis data dan aksi yang meminta persetujuan, bukan urutan langkahnya. Dua _run_ yang benar bisa menempuh jalan berbeda. Lumbung menjalankan skenario ini setiap kali _prompt_, _tool_, atau model berubah, dengan cara yang sama seperti himpunan evaluasi di #bab(21).

#daftar-periksa(
  [Apakah masalah ini benar-benar butuh _agent_, atau cukup dengan _workflow_ yang langkahnya tetap?],
  [Apakah setiap _run_ punya batas langkah, batas token, dan deteksi panggilan yang berulang?],
  [Apakah argumen _tool_ divalidasi sebelum dijalankan, dan kesalahannya dikembalikan ke model?],
  [Apakah identitas dan hak akses pengguna diambil dari sesi, bukan dari argumen yang ditulis model?],
  [Apa yang terjadi pada _run_ yang sedang berjalan saat Pod dimatikan? Apakah efek sampingnya idempoten?],
  [Aksi mana yang butuh persetujuan manusia, dan apakah layar persetujuan menampilkan data asli, bukan ringkasan LLM?],
  [Siapa pemilik setiap _tool_ atau server MCP, dan apakah pemiliknya sama dengan pemilik datanya?],
  [Bagaimana memori jangka panjang bisa dilihat dan dikoreksi oleh pengguna?],
)

#latihan(
  [Ambil satu fitur AI yang sedang Anda rancang. Tempatkan fitur itu di @gbr-20-spektrum. Tulis satu paragraf tentang mengapa fitur itu tidak bisa digeser satu langkah ke kiri.],
  [Rancang ulang tiga _tool_ dari sistem Anda dengan prinsip _poka-yoke_. Untuk setiap _tool_, tulis satu kesalahan yang mungkin dibuat model dengan skema lama dan bagaimana skema baru mencegahnya.],
  [Ubah @kode-20-loop agar memakai `langkah_tahan_gagal` dari @kode-20-durable untuk setiap panggilan LLM dan _tool_. Apa yang harus diubah agar riwayat bisa dibangun ulang dari tabel `langkah_agent`?],
  [Tulis ADR untuk keputusan "server MCP dimiliki tim pemilik data". Sertakan minimal dua konsekuensi negatif.],
  [Gambar sequence diagram untuk kasus pemasok menolak usulan harga. Apa yang dikirim ke LLM setelah penolakan, dan bagaimana mencegah model langsung mengusulkan harga yang hampir sama?],
)
