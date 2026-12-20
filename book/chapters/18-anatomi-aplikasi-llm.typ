#import "../template.typ": *
#import "../components.typ": *
#import "../diagrams.typ": *

// Kode panjang boleh terpotong di batas halaman, agar tidak meninggalkan halaman kosong.
#show figure.where(kind: raw): set block(breakable: true)

= Anatomi Aplikasi LLM <bab-18>

Fitur AI pertama Lumbung lahir pada awal 2025 di tiga tim yang berbeda. Dimas membangun Tanya Lumbung. Tim Katalog membuat ringkasan ulasan produk. Tim Pemasok mencoba _agent_ pengatur stok, yaitu asisten yang bisa mengubah data stok sendiri. Ketiganya memanggil model bahasa besar (_large language model_, LLM) lewat SDK vendor, langsung dari kodenya masing-masing dan dengan kunci API masing-masing.

Tiga bulan kemudian, masalah datang bersamaan. Vendor mengumumkan bahwa model yang dipakai Tanya Lumbung akan dihentikan, padahal nama model itu tertulis di 14 tempat di tiga repositori. Pada suatu Selasa sore, API vendor terganggu selama 40 menit, dan Tanya Lumbung ikut mati karena tidak punya model cadangan. Lalu tagihan bulan Mei datang: Rp96 juta, padahal anggarannya Rp30 juta. Vendor menagih per token, yaitu potongan kecil teks yang dibaca dan ditulis model. Tidak ada yang bisa menjawab fitur mana yang menghabiskan uang itu, karena tidak ada yang mencatat token per fitur.

Tidak satu pun masalah ini soal kecerdasan model. Semuanya soal arsitektur: di mana model dipanggil, siapa yang memegang kunci, dan apa yang dicatat. Bab ini membuka Bagian V dengan menguraikan bagian-bagian yang ada di hampir setiap aplikasi LLM.

Setelah membaca bab ini, Anda akan bisa memisahkan kode aplikasi dari vendor lewat port `LLMClient`, merancang model _gateway_, dan menangani keluaran terstruktur, _streaming_, serta riwayat percakapan.

== Peran fullstack AI engineer

Orang yang mengerjakan semua ini biasanya disebut _fullstack AI engineer_. Ia bukan peneliti yang melatih model dari nol. Ia membangun produk di sekitar model yang sudah ada: memilih model, menyusun _prompt_ (instruksi dan data yang dikirim ke model), menghubungkan model dengan data perusahaan, mengukur kualitasnya, dan menjaga semuanya tetap berjalan di produksi.

Pekerjaan ini menyentuh hampir semua lapisan aplikasi. @tbl-18-peran memetakan keterampilannya, dengan contoh dari pekerjaan Dimas dalam satu kuartal.

#figure(
  table(
    columns: (0.8fr, 1.7fr, 1.7fr),
    [Area], [Yang dikerjakan], [Contoh di Lumbung],
    [Produk], [Menentukan di mana LLM membantu dan di mana berisiko. Menulis kriteria jawaban yang baik.], [Tanya Lumbung tidak menjawab sengketa pembayaran dan langsung mengalihkan ke petugas.],
    [_Backend_], [API, orkestrasi, antrean, basis data, integrasi dengan _service_ lain.], [_Endpoint_ _streaming_ Tanya Lumbung dan _tool_ cek status pesanan.],
    [_Frontend_], [Jawaban yang mengalir, status "sedang mencari", kutipan sumber, tombol umpan balik.], [Komponen _chat_ yang tetap bisa dipakai saat sinyal seluler putus-sambung.],
    [Data], [Ingestion dokumen, _chunking_, _embedding_, kualitas data sumber.], [_Pipeline_ dokumen kebijakan (#bab(19)).],
    [Evaluasi], [Himpunan evaluasi, metrik, penilai otomatis, eksperimen.], [Gerbang evaluasi sebelum mengganti model (#bab(21)).],
    [Operasional AI], [Model _gateway_, biaya, latensi, _guardrail_, pemantauan.], [Alert saat biaya harian sebuah fitur melewati anggaran.],
  ),
  caption: [Keterampilan _fullstack AI engineer_ dan contohnya di Lumbung.],
) <tbl-18-peran>

Tidak ada yang ahli di keenam area sekaligus. Yang membedakan _fullstack AI engineer_ adalah kemampuan melihat sambungan di antara area itu. Perubahan kecil pada _prompt_ bisa mengubah format keluaran. Format yang berubah merusak _parser_ di _backend_, lalu tampilan di _frontend_ menjadi kosong. Orang yang hanya memegang satu lapisan sering tidak melihat rantai seperti ini.

== Sifat LLM yang memengaruhi arsitektur

LLM bekerja dengan menebak kelanjutan teks, satu token demi satu token. Anda tidak perlu memahami cara kerja _transformer_, arsitektur jaringan saraf di baliknya, untuk merancang aplikasi LLM. Yang perlu dipahami adalah beberapa sifat model yang berdampak langsung pada desain sistem.

=== Token dan jendela konteks

LLM tidak membaca huruf atau kata, tetapi token. Token adalah potongan teks hasil pemecahan oleh _tokenizer_ milik model. Satu token bisa berupa kata utuh, sebagian kata, atau tanda baca. Teks bahasa Indonesia biasanya menghasilkan lebih banyak token per kata daripada teks bahasa Inggris, karena _tokenizer_ kebanyakan model dibentuk dari lebih banyak teks bahasa Inggris. Jadi jangan memakai jumlah kata untuk menghitung biaya. Ukur dengan _tokenizer_ model yang Anda pakai.

Jendela konteks (_context window_) adalah batas jumlah token yang bisa diproses model dalam satu panggilan, termasuk masukan dan keluarannya. Model saat ini punya jendela dari puluhan ribu sampai lebih dari satu juta token. Angka sebesar itu menggoda untuk memasukkan apa saja ke _prompt_. Ada tiga alasan untuk menahan diri. Biaya naik sebanding dengan jumlah token masukan. Latensi naik, karena model harus memproses semua masukan sebelum menghasilkan token pertama. Kualitas juga bisa turun: Nelson Liu dan rekan-rekannya menemukan bahwa model lebih jarang memakai informasi yang terletak di tengah konteks yang panjang.#footnote[Nelson F. Liu dkk., "Lost in the Middle: How Language Models Use Long Contexts", arXiv:2307.03172, 2023.]

=== Temperature dan jawaban yang tidak selalu sama

_Temperature_ mengatur seberapa acak model memilih token berikutnya. Nilai rendah, sekitar 0 sampai 0,3, membuat model hampir selalu memilih token yang paling mungkin. Nilai ini cocok untuk ekstraksi data dan jawaban faktual. Nilai tinggi membuat jawaban lebih beragam, misalnya untuk menulis beberapa variasi deskripsi produk.

_Temperature_ 0 tidak menjamin jawaban yang sama. Penyedia model memproses banyak permintaan sekaligus, dan perbedaan kecil dalam perhitungan bisa mengubah pilihan token. Penyedia juga bisa memperbarui model di balik nama yang sama. Akibatnya bagi arsitektur: jangan menulis tes yang membandingkan keluaran LLM dengan teks persis. Ukur sifat keluarannya, misalnya apakah JSON-nya valid, apakah sumbernya disebut, atau apakah skor penilaiannya di atas ambang (#bab(21)).

=== Latensi: dua angka, bukan satu

Latensi LLM punya dua komponen. Waktu token pertama (_time to first token_, TTFT) adalah jeda dari permintaan dikirim sampai token pertama keluar. Angka ini dipengaruhi panjang masukan dan antrean di penyedia. Komponen kedua adalah kecepatan keluaran, yaitu berapa token per detik yang dihasilkan setelah token pertama.

Keduanya menentukan waktu total. Misalkan TTFT 700 ms, kecepatan 60 token per detik, dan jawaban 400 token. Waktu totalnya 0,7 + 400/60 ≈ 7,4 detik. Tujuh detik menatap layar kosong terasa lama. Karena itu Lumbung menargetkan TTFT di bawah 1,5 detik, bukan waktu total, lalu menampilkan jawaban sedikit demi sedikit. Batas `max_tokens`, yaitu jumlah token keluaran paling banyak, juga menjadi alat untuk latensi, bukan hanya untuk biaya. Jawaban yang dibatasi 300 token selesai lebih cepat daripada jawaban 1.000 token.

=== Biaya per token

Penyedia API menagih per token, dengan harga berbeda untuk masukan dan keluaran. Token keluaran biasanya beberapa kali lebih mahal. Biaya satu permintaan dihitung dengan rumus sederhana: token masukan dikali harga masukan, ditambah token keluaran dikali harga keluaran.

@gbr-18-biaya menunjukkan akibatnya. Dengan jawaban tetap 400 token, biaya permintaan naik lurus mengikuti panjang konteks. Pada konteks pendek, biaya keluaran masih terasa. Pada konteks 32.000 token, hampir seluruh biaya berasal dari masukan, misalnya dokumen yang ikut dikirim atau riwayat percakapan yang tidak pernah dipangkas.

#gambar(
  grafik(
    xlabel: [Panjang konteks masukan (ribu token)],
    ylabel: [Biaya per permintaan (Rp)],
    legend: (position: top + left),
    ylim: (0, 1800),
    yaxis: (ticks: ((0, [0]), (400, [400]), (800, [800]), (1200, [1.200]), (1600, [1.600]))),
    lq.plot((1, 4, 8, 16, 24, 32), (144, 288, 480, 864, 1248, 1632), mark: "o", label: [`lumbung-besar`]),
    lq.plot((1, 4, 8, 16, 24, 32), (48, 96, 160, 288, 416, 544), mark: "s", label: [`lumbung-sedang`]),
    lq.plot((1, 4, 8, 16, 24, 32), (6.24, 13.44, 23.04, 42.24, 61.44, 80.64), mark: "d", label: [`lumbung-kecil`]),
  ),
  [Biaya satu permintaan dengan jawaban 400 token. Harga per juta token masukan dan keluaran: `lumbung-besar` Rp48.000 dan Rp240.000, `lumbung-sedang` Rp16.000 dan Rp80.000, `lumbung-kecil` Rp2.400 dan Rp9.600. #ilustratif],
  label: <gbr-18-biaya>,
)

Grafik ini juga menunjukkan bahwa pilihan model sering lebih menentukan daripada panjang _prompt_. Permintaan 32.000 token ke `lumbung-kecil` masih lebih murah daripada permintaan 1.000 token ke `lumbung-besar`. #bab(19) dan #bab(23) memakai sifat ini: model kecil untuk langkah sederhana, model besar hanya untuk jawaban akhir.

== Arsitektur referensi

Hampir semua aplikasi LLM yang serius tersusun dari bagian-bagian yang sama, walaupun namanya berbeda di setiap perusahaan. @gbr-18-referensi menunjukkan susunan yang dipakai Lumbung.

#gambar(
  arsitektur(
    spacing: (9mm, 8mm),
    svc((1, -1.3), [_Tool_], ket: [_service_ Pesanan, Stok]),
    bahaya((2, -1.3), [_Guardrail_], ket: [masukan dan keluaran]),
    kotak((3, -1.3), [Evaluasi & observabilitas], ket: [_trace_, token, skor]),
    svc((0, 0), [Klien], ket: [web, aplikasi]),
    svc((1, 0), [API aplikasi], ket: [autentikasi, sesi]),
    svc((2, 0), [Orkestrasi], ket: [alur per fitur]),
    svc((3, 0), [Model _gateway_], ket: [alias, _fallback_, biaya]),
    store((1, 1.4), [Riwayat], ket: [PostgreSQL]),
    store((2, 1.4), [Indeks], ket: [_retrieval_]),
    llm((3, 1.4), [Penyedia model], ket: [API vendor]),
    edge((0, 0), (1, 0), "-|>"),
    edge((1, 0), (2, 0), "-|>"),
    edge((2, 0), (3, 0), "-|>"),
    edge((3, 0), (3, 1.4), "-|>"),
    edge((2, 0), (2, 1.4), "-|>"),
    edge((2, 0), (1, 1.4), "<|-|>"),
    edge((2, 0), (1, -1.3), "-|>"),
    edge((2, 0), (2, -1.3), "<|-|>"),
    edge((3, 0), (3, -1.3), "--|>"),
    edge((2, 0), (3, -1.3), "--|>"),
  ),
  [Arsitektur referensi aplikasi LLM di Lumbung. Hanya model _gateway_ yang berbicara dengan penyedia model. Garis putus-putus adalah data _trace_ dan metrik.],
  label: <gbr-18-referensi>,
)

Tanggung jawab setiap bagian:

- Klien dan API aplikasi menangani tampilan, autentikasi, sesi, dan batas laju per pengguna. Keduanya tidak tahu apa-apa tentang model.
- Orkestrasi berisi logika per fitur. Bagian ini menyusun _prompt_, mengambil dokumen dari indeks (#bab(19)), memanggil _tool_, lalu memvalidasi keluaran. _Tool_ adalah fungsi aplikasi yang boleh diminta model untuk dijalankan, misalnya cek status pesanan (#bab(20)). Bagian orkestrasi inilah yang paling sering berubah.
- Riwayat menyimpan percakapan dan dibahas di akhir bab ini.
- _Guardrail_ adalah pagar pengaman yang memeriksa masukan dan keluaran sebelum sampai ke model atau ke pengguna (#bab(22)).
- Evaluasi dan observabilitas mencatat setiap langkah sebagai _trace_ dan mengukur kualitas jawaban (#bab(21)).

Garis paling penting di gambar itu justru garis yang tidak ada. Klien dan API aplikasi tidak pernah berbicara langsung dengan penyedia model. Orkestrasi pun tidak memegang kunci API vendor. Semua panggilan ke model lewat satu jalur, sehingga ada satu tempat untuk mengganti model, mencatat biaya, dan menahan lalu lintas saat ada masalah.

== Port LLMClient

Masalah pertama Lumbung, nama model di 14 tempat, adalah masalah _coupling_ ke vendor. Jawabannya pola port dan adapter dari #bab(5). Kode aplikasi bergantung pada antarmuka milik Lumbung, dan hanya adapter yang mengenal vendor. @kode-18-port menunjukkan antarmuka itu secara lengkap. Semua bab di Bagian V memakainya.

#figure(
  ```python
  from collections.abc import AsyncIterator
  from typing import Any, Literal, Protocol

  from pydantic import BaseModel

  class Message(BaseModel):
      role: Literal["system", "user", "assistant", "tool"]
      content: str

  class ToolSpec(BaseModel):
      name: str
      description: str
      parameters: dict[str, Any]  # JSON Schema

  class ToolCall(BaseModel):
      id: str
      name: str
      arguments: dict[str, Any]

  class LLMResponse(BaseModel):
      text: str
      tool_calls: list[ToolCall] = []
      input_tokens: int
      output_tokens: int
      model: str

  class LLMClient(Protocol):
      async def generate(
          self,
          messages: list[Message],
          *,
          model: str,
          max_tokens: int = 1024,
          temperature: float = 0.2,
          tools: list[ToolSpec] | None = None,
      ) -> LLMResponse: ...

      def stream(
          self,
          messages: list[Message],
          *,
          model: str,
          max_tokens: int = 1024,
      ) -> AsyncIterator[str]: ...

  class EmbeddingClient(Protocol):
      async def embed(self, texts: list[str]) -> list[list[float]]: ...
  ```,
  caption: [Kontrak kode AI Lumbung. Kode fitur hanya mengenal tipe-tipe ini, tidak pernah SDK vendor.],
) <kode-18-port>

Setiap detail di antarmuka itu adalah keputusan:

- Semua tipe milik Lumbung. `Message`, `ToolSpec`, dan `LLMResponse` adalah model Pydantic biasa. Kode orkestrasi tidak pernah mengimpor SDK vendor, sehingga mengganti vendor tidak menyentuh kode fitur.
- `model` berisi alias, bukan nama produk vendor. Kode fitur menulis `"lumbung-besar"` (paling mampu dan mahal), `"lumbung-sedang"`, atau `"lumbung-kecil"` (murah dan cepat). Model _gateway_ memetakan alias itu ke model nyata. Saat vendor menghentikan sebuah model, yang berubah hanya satu baris konfigurasi.
- Argumen setelah tanda `*` wajib ditulis dengan nama. Panggilan `generate(pesan, model="lumbung-kecil", max_tokens=200)` lebih mudah ditinjau daripada deretan nilai tanpa nama.
- Nilai bawaannya sengaja dibuat aman. `max_tokens=1024` membatasi biaya jika pemanggil lupa mengisinya. `temperature=0.2` cocok untuk sebagian besar fitur Lumbung yang faktual.
- `LLMResponse` selalu membawa jumlah token dan nama model yang benar-benar menjawab. Setiap panggilan bisa dihitung biayanya, dan log tetap jujur saat _gateway_ memakai model cadangan.
- `stream()` hanya mengembalikan teks. Di Lumbung, _streaming_ (mengirim jawaban sepotong demi sepotong) hanya dipakai untuk jawaban akhir, bukan untuk langkah _tool calling_, yaitu saat model meminta _tool_ dijalankan. _Gateway_ yang mencatat jumlah token untuk panggilan _streaming_.
- `EmbeddingClient` dipisah. Model _embedding_ mengubah teks menjadi deretan angka (vektor) untuk pencarian berdasarkan makna (#bab(19)). Pola pemanggilannya berbeda: berkelompok, sering di latar belakang, dan oleh _pipeline_ ingestion.

Satu detail Python sering membingungkan. `generate()` ditulis dengan `async def`, sedangkan `stream()` hanya `def` yang mengembalikan `AsyncIterator[str]`. Alasannya, implementasi `stream()` berupa _async generator_, yaitu fungsi `async def` yang berisi `yield`. Memanggil fungsi seperti itu langsung menghasilkan iterator tanpa `await`. Pemakainya cukup menulis `async for teks in llm.stream(...)`.

Karena `LLMClient` adalah `Protocol`, adapter tidak perlu mewarisi kelas apa pun. Kelas yang punya dua metode dengan bentuk yang sama sudah dianggap memenuhi antarmuka. Ini memudahkan tes. Adapter palsu yang mengembalikan jawaban yang sudah disiapkan cukup ditulis dalam sepuluh baris, tanpa jaringan dan tanpa biaya. #bab(5) menunjukkan contohnya, `LLMPalsu`.

== Adapter ke API yang kompatibel OpenAI

Lumbung punya beberapa adapter. Yang paling sering dipakai justru yang paling sederhana: adapter ke API HTTP berformat Chat Completions milik OpenAI. Format ini sudah menjadi bahasa bersama. Banyak penyedia model menawarkan _endpoint_ yang kompatibel, begitu juga server inferensi, yaitu server untuk menjalankan model sendiri, seperti vLLM (#bab(24)). Model _gateway_ Lumbung pun berbicara dengan format yang sama, sehingga satu adapter cukup untuk memanggil _gateway_ dari _service_ mana pun. @kode-18-adapter menunjukkan bagian `generate()`.

#figure(
  ```python
  import json
  from collections.abc import AsyncIterator
  from typing import Any

  import httpx


  class KlienKompatibelOpenAI:
      """Adapter LLMClient untuk API berformat Chat Completions."""

      def __init__(self, base_url: str, api_key: str) -> None:
          self._http = httpx.AsyncClient(
              base_url=base_url,
              headers={"Authorization": f"Bearer {api_key}"},
              timeout=httpx.Timeout(30.0, connect=3.0),
          )

      def _isi(
          self, messages: list[Message], model: str, max_tokens: int
      ) -> dict[str, Any]:
          return {
              "model": model,
              "messages": [m.model_dump() for m in messages],
              "max_tokens": max_tokens,
          }

      async def generate(
          self,
          messages: list[Message],
          *,
          model: str,
          max_tokens: int = 1024,
          temperature: float = 0.2,
          tools: list[ToolSpec] | None = None,
      ) -> LLMResponse:
          isi = self._isi(messages, model, max_tokens)
          isi["temperature"] = temperature
          if tools:
              isi["tools"] = [
                  {"type": "function", "function": t.model_dump()}
                  for t in tools
              ]
          r = await self._http.post("chat/completions", json=isi)
          r.raise_for_status()
          data = r.json()
          pesan = data["choices"][0]["message"]
          return LLMResponse(
              text=pesan.get("content") or "",
              tool_calls=[
                  ToolCall(
                      id=tc["id"],
                      name=tc["function"]["name"],
                      arguments=json.loads(tc["function"]["arguments"]),
                  )
                  for tc in pesan.get("tool_calls") or []
              ],
              input_tokens=data["usage"]["prompt_tokens"],
              output_tokens=data["usage"]["completion_tokens"],
              model=data["model"],
          )
  ```,
  caption: [Adapter `LLMClient` ke API berformat Chat Completions memakai httpx. Ini contoh; sesuaikan dengan dokumentasi penyedia yang Anda pakai.],
) <kode-18-adapter>

Beberapa hal sengaja ditangani di adapter, bukan di kode fitur. Adapter menerjemahkan nama _field_ vendor seperti `prompt_tokens` ke nama milik Lumbung, `input_tokens`. Adapter juga mengubah argumen _tool_ dari teks JSON menjadi `dict`. Dokumentasi OpenAI sendiri mengingatkan bahwa model tidak selalu menghasilkan JSON yang valid untuk argumen ini. Karena itu kode produksi Lumbung menangkap `json.JSONDecodeError` di titik ini dan mengubahnya menjadi _error_ yang bisa ditangani orkestrator (#bab(20)).

Perbedaan kecil antarpenyedia juga berhenti di adapter. Contohnya, API OpenAI kini menyarankan `max_completion_tokens` sebagai pengganti `max_tokens`, sementara banyak server kompatibel masih memakai `max_tokens`. Jika Lumbung harus mengganti nama parameter itu, hanya adapter yang berubah.

_Timeout_ juga diatur di sini: 3 detik untuk membuka koneksi dan 30 detik untuk menunggu data. httpx tidak punya batas waktu total untuk satu permintaan. Orkestrator memasang batas total itu sendiri dengan `asyncio.timeout()`, misalnya 20 detik untuk satu panggilan `generate()`. Panggilan _streaming_ memakai tiga batas terpisah (#bab(13)).

@kode-18-stream melengkapi adapter dengan `stream()`. Penyedia mengirim jawaban sebagai Server-Sent Events: setiap baris diawali `data: ` dan berisi potongan JSON, lalu diakhiri `data: [DONE]`.

#figure(
  ```python
      async def stream(
          self,
          messages: list[Message],
          *,
          model: str,
          max_tokens: int = 1024,
      ) -> AsyncIterator[str]:
          isi = self._isi(messages, model, max_tokens)
          isi["stream"] = True
          async with self._http.stream(
              "POST", "chat/completions", json=isi
          ) as r:
              r.raise_for_status()
              async for baris in r.aiter_lines():
                  if not baris.startswith("data: "):
                      continue  # baris kosong atau komentar SSE
                  data = baris.removeprefix("data: ")
                  if data == "[DONE]":
                      break
                  for pilihan in json.loads(data).get("choices", []):
                      teks = pilihan.get("delta", {}).get("content")
                      if teks:
                          yield teks
  ```,
  caption: [Metode `stream()` pada adapter yang sama. Blok `async with` menutup koneksi saat pemakai berhenti membaca.],
) <kode-18-stream>

Di dalam _gateway_, adapter yang sama mengirim `stream_options` dengan `include_usage` bernilai `true`. Dengan opsi itu, penyedia mengirim jumlah token di potongan terakhir sebelum `[DONE]`, sehingga biaya panggilan _streaming_ tetap bisa dicatat.

== Model gateway Lumbung

Setelah gangguan 40 menit dan tagihan Rp96 juta, Lumbung memutuskan bahwa semua panggilan ke model harus lewat satu _service_ internal: model _gateway_. @gbr-18-gateway menunjukkan posisinya. Tugasnya ada enam:

1. Memetakan alias ke rute. Setiap alias punya daftar rute berurutan. Contohnya, `lumbung-besar` diarahkan ke model andalan Vendor A, dengan model setara di Vendor B sebagai cadangan.
2. Mencoba ulang dan beralih. _Error_ sementara seperti HTTP 429, _error_ 5xx, dan _timeout_ dicoba ulang dengan _exponential backoff_ dan _jitter_ (#bab(13)). Jika rute utama tetap gagal, permintaan pindah ke rute berikutnya.
3. Membatasi laju per fitur. Setiap fitur punya kuota token per menit dan anggaran harian. Fitur yang lepas kendali tidak boleh menghabiskan kuota fitur lain di akun vendor yang sama.
4. Mencatat token dan biaya per fitur, per alias, dan per model nyata.
5. Memegang kunci API vendor. _Service_ lain hanya memegang kunci internal, satu per fitur. Kunci internal inilah yang memberi tahu _gateway_ fitur mana yang sedang memanggil.
6. Menjadi satu titik pengamatan. Setiap panggilan menghasilkan _span_ dengan atribut token, latensi, dan rute (#bab(15)).

#gambar(
  arsitektur(
    spacing: (14mm, 5mm),
    svc((0, 0), [Tanya Lumbung]),
    svc((0, 1), [Pencarian produk]),
    svc((0, 2), [Ringkasan ulasan]),
    svc((0, 3), [_Agent_ pemasok]),
    svc((1, 1.5), [Model _gateway_], ket: [alias dan rute\ _retry_ dan _fallback_\ batas laju per fitur\ kunci API vendor\ catat token dan biaya], width: 34mm),
    llm((2, 0.6), [Vendor A], ket: [rute utama]),
    llm((2, 2.4), [Vendor B], ket: [rute cadangan]),
    store((1, 3.15), [Log penggunaan], ket: [token, biaya, latensi]),
    edge((0, 0), (1, 1.5), "-|>"),
    edge((0, 1), (1, 1.5), "-|>"),
    edge((0, 2), (1, 1.5), "-|>"),
    edge((0, 3), (1, 1.5), "-|>"),
    edge((1, 1.5), (2, 0.6), "-|>"),
    edge((1, 1.5), (2, 2.4), "--|>"),
    edge((1, 1.5), (1, 3.15), "-|>"),
  ),
  [Model _gateway_ Lumbung. Garis putus-putus adalah rute cadangan yang dipakai saat rute utama gagal. Setiap fitur memegang kunci internalnya sendiri; hanya _gateway_ yang memegang kunci vendor.],
  label: <gbr-18-gateway>,
)

@kode-18-gateway menunjukkan inti tugas kedua dan keempat: mencoba ulang, beralih rute, lalu mencatat biaya.

#figure(
  ```python
  from dataclasses import dataclass
  from typing import Any

  import httpx
  from tenacity import AsyncRetrying, retry_if_exception
  from tenacity import stop_after_attempt, wait_random_exponential


  @dataclass(frozen=True)
  class Rute:
      klien: LLMClient
      model_vendor: str
      harga_masuk: float  # rupiah per 1 juta token
      harga_keluar: float


  def sementara(e: BaseException) -> bool:
      if isinstance(e, httpx.HTTPStatusError):
          return e.response.status_code in {429, 500, 502, 503, 504}
      return isinstance(e, httpx.TransportError)


  @dataclass
  class GerbangModel:
      rute: dict[str, list[Rute]]  # alias -> rute, urut prioritas
      pencatat: PencatatBiaya

      async def teruskan(
          self, fitur: str, alias: str, pesan: list[Message], **kw: Any
      ) -> LLMResponse:
          galat: BaseException | None = None
          for r in self.rute[alias]:
              try:
                  async for coba in AsyncRetrying(
                      stop=stop_after_attempt(2),
                      wait=wait_random_exponential(0.3, max=2),
                      retry=retry_if_exception(sementara),
                      reraise=True,
                  ):
                      with coba:
                          resp = await r.klien.generate(
                              pesan, model=r.model_vendor, **kw
                          )
              except Exception as e:
                  if not sementara(e):
                      raise  # error permanen: jangan dialihkan
                  galat = e
                  continue  # pindah ke rute cadangan
              biaya = (
                  resp.input_tokens * r.harga_masuk
                  + resp.output_tokens * r.harga_keluar
              ) / 1_000_000
              await self.pencatat.catat(fitur, alias, resp, biaya)
              return resp
          raise RuntimeError(f"semua rute {alias} gagal") from galat
  ```,
  caption: [Inti model _gateway_: _retry_ untuk _error_ sementara, _fallback_ ke rute berikutnya, dan pencatatan biaya per fitur.],
) <kode-18-gateway>

Dua hal di kode itu sering salah di implementasi pertama. Pertama, tidak semua _error_ layak dicoba ulang. Permintaan yang ditolak dengan HTTP 400 karena _prompt_ terlalu panjang akan ditolak lagi oleh rute mana pun. Kedua, jumlah percobaan dikali jumlah rute. Dua percobaan di dua rute berarti sampai empat panggilan untuk satu permintaan pengguna. Saat penyedia sedang kewalahan, _retry_ dari ribuan klien justru memperparah keadaan, jadi jumlah percobaan sengaja dibuat kecil.

_Fallback_ untuk _streaming_ punya aturan tambahan yang sudah disinggung di #bab(13). _Gateway_ hanya boleh beralih ke rute cadangan sebelum token pertama dikirim ke pemanggil. Setelah sebagian jawaban sampai ke pengguna, mengganti model di tengah kalimat menghasilkan jawaban yang tidak runtut. Jika rute gagal setelah token pertama, _gateway_ meneruskan _error_ itu, dan klien menampilkan pesan bahwa jawaban terputus.

Model cadangan juga harus diuji. Model dari vendor lain menulis dengan gaya berbeda, dan kadang gagal mematuhi format yang dipatuhi model utama. Lumbung menjalankan himpunan evaluasi yang sama (#bab(21)) untuk setiap rute cadangan, bukan hanya rute utama.

#tradeoff(judul: [_Service_ terpisah atau pustaka bersama])[
  _Gateway_ bisa dibuat sebagai pustaka yang dipasang di setiap _service_, atau sebagai _service_ tersendiri. Pustaka tidak menambah lompatan jaringan. Kelemahannya, kunci API vendor tersebar di semua _service_, dan memperbarui logika _fallback_ berarti merilis ulang semua pemakainya. _Service_ tersendiri menambah sekitar 5 ms per panggilan dan menjadi komponen kritis yang harus selalu hidup. Lumbung memilih _service_ tersendiri dengan minimal tiga replika, karena empat tim memanggil model dan kunci vendor harus ada di satu tempat. Untuk satu tim dengan satu fitur AI, pustaka sudah cukup. Proyek sumber terbuka seperti LiteLLM juga menyediakan _gateway_ siap pakai yang layak dicoba sebelum menulis sendiri.
]

== Prompt sebagai artefak

Pada 2025, _prompt_ ringkasan ulasan pernah berubah sebagai bagian dari perbaikan _bug_ yang tidak berhubungan. Tidak ada yang sadar sampai seminggu kemudian, saat ringkasan mulai menyebut nama pembeli. _Prompt_ adalah kode yang mengendalikan perilaku sistem. Perlakukan _prompt_ seperti kode: disimpan di repositori, punya versi, ditinjau, dan dites.

Lumbung menyimpan setiap _prompt_ sebagai berkas tersendiri, bukan sebagai _string_ yang terselip di fungsi Python:

```text
prompts/
  ringkas_ulasan/
    v3.md          # teks prompt + metadata (alias model, max_tokens)
    v4.md
    contoh.jsonl   # masukan contoh untuk tes
  tanya_lumbung/
    sistem/v12.md
    tulis_ulang_kueri/v2.md
```

Aturan yang menyertainya sederhana:

- Versi lama tidak pernah diubah. Setiap perubahan membuat berkas versi baru. Dengan begitu setiap jawaban di log bisa dilacak ke teks _prompt_ yang persis, misalnya `ringkas_ulasan@v4`.
- Versi yang aktif ditentukan konfigurasi, bukan kode. Versi baru bisa dirilis bertahap dengan _feature flag_, seperti rilis canary di #bab(16).
- Variabel di _template_ diisi dengan cara yang gagal keras jika ada yang terlupa. Lumbung memakai `string.Template` dari pustaka standar, karena `substitute()` melempar `KeyError` jika ada variabel tanpa nilai.
- Setiap versi punya dua lapis tes. Tes biasa di CI memeriksa bahwa _template_ bisa diisi dan panjangnya masih dalam anggaran token. Evaluasi kualitas memeriksa jawaban model terhadap himpunan contoh (#bab(21)).

== Keluaran terstruktur

Banyak fitur LLM tidak menampilkan teks bebas ke pengguna. Fitur itu menghasilkan data untuk diproses kode. Ringkasan ulasan Lumbung, misalnya, harus berupa sentimen dan daftar poin plus-minus yang ditampilkan sebagai komponen di halaman produk. Jika model menjawab dengan paragraf, halaman produk rusak.

Polanya ada empat langkah. Tentukan skema dengan Pydantic. Minta model menjawab dalam JSON sesuai skema. Validasi jawabannya. Jika validasi gagal, kirim pesan _error_-nya kembali ke model untuk diperbaiki. @kode-18-terstruktur menunjukkan polanya.

#figure(
  ```python
  import json
  from typing import Literal

  from pydantic import BaseModel, Field, ValidationError


  class RingkasanUlasan(BaseModel):
      sentimen: Literal["positif", "campuran", "negatif"]
      poin_plus: list[str] = Field(max_length=3)
      poin_minus: list[str] = Field(max_length=3)


  class KeluaranTidakValid(Exception):
      pass


  async def minta_terstruktur[T: BaseModel](
      llm: LLMClient,
      pesan: list[Message],
      skema: type[T],
      *,
      model: str,
      maks_perbaikan: int = 2,
  ) -> T:
      instruksi = Message(
          role="system",
          content="Jawab HANYA dengan JSON yang sesuai skema berikut:\n"
          + json.dumps(skema.model_json_schema()),
      )
      riwayat = [instruksi, *pesan]
      for _ in range(maks_perbaikan + 1):
          r = await llm.generate(riwayat, model=model, temperature=0)
          try:
              return skema.model_validate_json(r.text)
          except ValidationError as e:
              riwayat += [
                  Message(role="assistant", content=r.text),
                  Message(role="user", content=f"JSON tidak valid:\n{e}"),
              ]
      raise KeluaranTidakValid(skema.__name__)
  ```,
  caption: [Keluaran terstruktur dengan validasi Pydantic. Pesan _error_ validasi dikirim kembali ke model sebagai bahan perbaikan.],
) <kode-18-terstruktur>

Ada tiga catatan dari pengalaman Lumbung. Pertama, banyak penyedia kini punya mode keluaran terstruktur yang memaksa model mengikuti JSON Schema. Pakai jika tersedia, tetapi tetap validasi di sisi Anda. Tidak semua rute di _gateway_ mendukung mode itu. Skema JSON juga tidak bisa menyatakan aturan bisnis, misalnya bahwa setiap poin harus berasal dari ulasan yang benar-benar ada.

Kedua, model kadang membungkus JSON dengan pagar kode Markdown. Membuang pagar itu sebelum validasi menghemat banyak percobaan ulang. Ketiga, setiap perbaikan adalah panggilan LLM yang dibayar. Catat tingkat perbaikan sebagai metrik. Jika angkanya naik, ada yang berubah di _prompt_ atau di model.

#insiden(judul: [Biaya hampir dua kali lipat tanpa ada yang mengubah kode])[
  Pada Agustus 2025, biaya harian fitur ringkasan ulasan naik dari sekitar Rp1,1 juta menjadi Rp2 juta. Tidak ada rilis di tim Katalog minggu itu. Dasbor _gateway_ menunjukkan penyebabnya dalam lima menit: tingkat perbaikan JSON naik dari 0,4% menjadi 38%.

  Vendor telah memperbarui model di balik nama yang dipakai alias `lumbung-kecil`. Versi barunya lebih sering menulis kalimat pembuka sebelum JSON. Setiap jawaban seperti itu gagal validasi dan memicu satu sampai dua panggilan tambahan.

  Tim memperbaiki dua hal. Rute di _gateway_ kini menyebut versi model yang dikunci, bukan nama yang bisa berubah diam-diam. Alert baru menyala jika tingkat perbaikan sebuah fitur melewati 5% selama satu jam.
]

== Streaming dengan Server-Sent Events

Target Tanya Lumbung adalah token pertama muncul dalam 1,5 detik. Target ini hanya masuk akal jika jawaban dikirim ke _browser_ sedikit demi sedikit, sejak token pertama keluar dari model. Cara paling sederhana untuk itu adalah Server-Sent Events (SSE).

SSE adalah respons HTTP biasa bertipe `text/event-stream` yang tidak langsung ditutup (lihat juga #bab(11)). Server terus menulis baris berformat `data: ...`, dan setiap blok yang diakhiri baris kosong adalah satu _event_. Berbeda dengan WebSocket, SSE hanya satu arah, dari server ke klien. Untuk asisten percakapan, satu arah sudah cukup, karena pertanyaan berikutnya dikirim sebagai permintaan baru. Keuntungannya, SSE berjalan di atas HTTP biasa, sehingga _load balancer_, autentikasi, dan _logging_ yang sudah ada tetap berlaku. @gbr-18-streaming menunjukkan alurnya dari _browser_ sampai penyedia model.

#gambar(
  urutan(
    ("Browser", "API Tanya", "Gateway", "Penyedia"),
    (
      ("Browser", "API Tanya", "POST /tanya/stream"),
      ("API Tanya", "Gateway", "stream: true"),
      ("Gateway", "Penyedia", "stream: true"),
      ("Penyedia", "Gateway", "token 1, 2, 3, ...", "balas"),
      ("Gateway", "API Tanya", "data: potongan", "balas"),
      ("API Tanya", "Browser", "event: token", "balas"),
      ("Penyedia", "Gateway", "usage, [DONE]", "balas"),
      ("Gateway", "API Tanya", "[DONE]", "balas"),
      ("API Tanya", "Browser", "event: selesai", "balas"),
    ),
  ),
  [Alur _streaming_ satu jawaban Tanya Lumbung. Token diteruskan begitu tiba di setiap lapisan. API Tanya menyimpan giliran ke riwayat setelah jawaban selesai.],
  label: <gbr-18-streaming>,
)

Sejak versi 0.135.0, FastAPI menyediakan dukungan SSE bawaan lewat `EventSourceResponse` dan `ServerSentEvent`. @kode-18-sse menunjukkan _endpoint_ Tanya Lumbung dalam bentuk ringkas.

#figure(
  ```python
  from collections.abc import AsyncIterable

  from fastapi import FastAPI
  from fastapi.sse import EventSourceResponse, ServerSentEvent
  from pydantic import BaseModel

  app = FastAPI()


  class Pertanyaan(BaseModel):
      percakapan_id: str
      teks: str


  @app.post("/tanya/stream", response_class=EventSourceResponse)
  async def tanya_stream(
      q: Pertanyaan,
  ) -> AsyncIterable[ServerSentEvent]:
      pesan = await susun_pesan(q)  # instruksi + riwayat + konteks
      bagian: list[str] = []
      try:
          async for teks in llm.stream(pesan, model="lumbung-besar"):
              bagian.append(teks)
              yield ServerSentEvent(data={"teks": teks}, event="token")
          status = "selesai"
      except Exception:
          log.exception("stream gagal di tengah jalan")
          galat = {"pesan": "Maaf, jawaban terputus."}
          yield ServerSentEvent(data=galat, event="galat")
          status = "terputus"
      await simpan_giliran(q, "".join(bagian), status)
      yield ServerSentEvent(raw_data="[DONE]", event="selesai")
  ```,
  caption: [_Endpoint_ _streaming_ dengan FastAPI. _Error_ setelah _streaming_ dimulai dikirim sebagai _event_, bukan kode status HTTP.],
) <kode-18-sse>

Empat hal sering terlewat saat pertama kali membangun _streaming_:

- _Error_ di tengah jalan. Begitu potongan pertama terkirim, kode status 200 sudah tidak bisa diubah. _Endpoint_ harus mengirim _error_ sebagai _event_ tersendiri, dan klien harus siap menampilkannya.
- Klien di _browser_. Seperti dibahas di #bab(11), API `EventSource` bawaan _browser_ hanya mendukung permintaan GET tanpa _body_. Untuk POST seperti di atas, _frontend_ Lumbung membaca aliran respons dengan `fetch`.
- _Proxy_ yang menahan respons. Nginx dan beberapa _load balancer_ menampung respons sebelum meneruskannya. Pada 2025, perubahan konfigurasi _ingress_ membuat TTFT di _browser_ naik menjadi 9 detik, padahal TTFT di server tetap 0,8 detik. Sejak itu Lumbung mengukur TTFT di sisi klien, bukan hanya di server.
- Pengguna yang pergi. Saat pengguna menutup tab, Starlette, fondasi FastAPI, berhenti mengalirkan respons, paling lambat saat potongan berikutnya gagal dikirim. Uji bahwa penghentian itu benar-benar merambat sampai ke koneksi ke penyedia, yang ditutup oleh `async with` di adapter. Jika rantai itu putus, model terus menghasilkan token, dan tagihan, untuk pembaca yang sudah tidak ada.

== Menyimpan riwayat percakapan

LLM tidak mengingat apa pun di antara dua panggilan. Asisten terlihat "ingat" karena aplikasi mengirim ulang riwayat percakapan di setiap giliran. Jadi riwayat adalah data milik aplikasi, dan cara menyimpannya adalah keputusan Anda.

Lumbung menyimpan riwayat di PostgreSQL dengan dua tabel. Tabel `percakapan` berisi pemilik, fitur, dan waktu mulai. Tabel `giliran` berisi satu baris per pesan: peran, isi, dan urutan. Tabel itu juga menyimpan metadata yang sangat berguna saat menyelidiki masalah, yaitu alias model, model nyata yang menjawab, versi _prompt_, jumlah token, dan status `selesai` atau `terputus`.

Mengapa basis data, bukan hanya Redis? Riwayat dipakai untuk lebih dari sekadar melanjutkan percakapan. Tim Dukungan Pelanggan membacanya saat pelanggan dialihkan ke petugas. Tim AI mengambil contoh percakapan yang gagal untuk himpunan evaluasi (#bab(21)). Data seperti ini perlu tahan lama dan bisa dikueri. Redis tetap dipakai sebagai _cache_ untuk percakapan yang sedang aktif.

Riwayat juga harus dipangkas sebelum dikirim ke model. Karena riwayat dikirim ulang setiap giliran, giliran ke-20 jauh lebih mahal daripada giliran pertama. Total biaya satu percakapan tumbuh kira-kira kuadratik terhadap jumlah giliran. Lumbung mengirim enam giliran terakhir apa adanya, ditambah ringkasan singkat dari giliran yang lebih lama. Teknik memori dan peringkasan dibahas di #bab(20), sedangkan anggaran token di #bab(23).

Terakhir, riwayat percakapan berisi data pribadi: alamat, nomor telepon, keluhan tentang pesanan tertentu. Lumbung menyimpannya selama 90 hari, menyamarkan data pribadi sebelum riwayat dipakai untuk evaluasi, dan membatasi akses baca ke peran tertentu. Pemilik riwayat adalah API aplikasi, bukan _gateway_. _Gateway_ sengaja dibuat tanpa _state_, sehingga data percakapan tidak tersebar ke komponen yang tidak membutuhkannya. Penyamaran data pribadi dibahas di #bab(22).

#daftar-periksa(
  [Apakah ada kode fitur yang mengimpor SDK vendor atau menulis nama model vendor secara langsung?],
  [Apakah setiap panggilan LLM tercatat lengkap dengan fitur, alias, model nyata, jumlah token, dan biaya?],
  [_Error_ mana yang dicoba ulang, berapa kali, dan apakah rute cadangan sudah lolos evaluasi yang sama dengan rute utama?],
  [Apakah _fallback_ untuk _streaming_ hanya terjadi sebelum token pertama dikirim?],
  [Apakah _prompt_ disimpan sebagai berkas berversi, dan apakah versinya tercatat di setiap log jawaban?],
  [Apakah keluaran terstruktur divalidasi di sisi aplikasi, dan apakah tingkat perbaikannya dipantau?],
  [Apakah TTFT diukur di sisi klien, bukan hanya di server?],
  [Bagaimana riwayat percakapan dipangkas, berapa lama disimpan, dan siapa yang boleh membacanya?],
)

#latihan(
  [Pakai kelas `LLMPalsu` dari #bab(5), yang mengembalikan jawaban yang sudah disiapkan satu per satu, untuk menguji @kode-18-terstruktur pada kasus JSON yang rusak di percobaan pertama. Pesan apa saja yang seharusnya diterima model pada percobaan kedua?],
  [Hitung biaya satu percakapan 10 giliran di Tanya Lumbung dengan `lumbung-besar`: instruksi sistem 800 token, potongan dokumen hasil pencarian (RAG, #bab(19)) 3.000 token per giliran, pertanyaan 40 token, dan jawaban 250 token. Bandingkan jika riwayat dikirim utuh dan jika hanya enam giliran terakhir. Pakai harga ilustratif di @gbr-18-biaya.],
  [Gambar ulang @gbr-18-gateway untuk perusahaan yang wajib memproses data pelanggan di dalam negeri. Rute mana yang berubah, dan bagaimana _gateway_ tahu permintaan mana yang membawa data pelanggan?],
  [Tambahkan Circuit Breaker sederhana ke @kode-18-gateway (lihat #bab(13)): jika sebuah rute gagal lima kali berturut-turut, lewati rute itu selama 30 detik.],
  [Tulis ADR tentang membuat model _gateway_ sebagai _service_ terpisah atau sebagai pustaka di tim Anda. Sertakan angka: jumlah tim, jumlah fitur AI, dan latensi tambahan yang masih bisa diterima.],
)
