#import "../template.typ": *
#import "../components.typ": *

#heading(level: 1, numbering: none)[Lampiran C: Bacaan Lanjut]
#set heading(numbering: none)

Daftar ini sengaja pendek. Setiap entri diberi satu atau dua kalimat tentang alasan membacanya, supaya Anda bisa memilih sesuai kebutuhan. Tahun yang dicantumkan adalah tahun edisi yang dirujuk di buku ini; beberapa buku sudah punya edisi yang lebih baru.

#let entri(judul, ket) = block(below: 0.9em, breakable: false)[
  #judul \
  #text(size: 9.4pt, fill: warna.abu)[#ket]
]

== Arsitektur perangkat lunak secara umum

#entri[Mark Richards dan Neal Ford, _Fundamentals of Software Architecture_, O'Reilly, 2020.][Pengantar paling praktis tentang karakteristik arsitektur, gaya arsitektur, dan peran arsitek. Banyak istilah di Bagian I dan II buku ini berasal dari sini.]
#entri[Neal Ford, Mark Richards, Pramod Sadalage, dan Zhamak Dehghani, _Software Architecture: The Hard Parts_, O'Reilly, 2021.][Lanjutan yang membahas keputusan sulit di sistem terdistribusi: memecah data, transaksi lintas _service_, dan kontrak.]
#entri[Len Bass, Paul Clements, dan Rick Kazman, _Software Architecture in Practice_, edisi ke-4, Addison-Wesley, 2021.][Rujukan klasik untuk skenario kualitas dan cara menilai arsitektur secara sistematis.]
#entri[John Ousterhout, _A Philosophy of Software Design_, Yaknyam Press, 2018.][Buku tipis tentang kompleksitas, modul dalam dan dangkal, serta cara menulis antarmuka yang baik.]
#entri[Neal Ford, Rebecca Parsons, Patrick Kua, dan Pramod Sadalage, _Building Evolutionary Architectures_, edisi ke-2, O'Reilly, 2022.][Sumber konsep _fitness function_ dan cara mengubah arsitektur secara bertahap.]
#entri[Matthew Skelton dan Manuel Pais, _Team Topologies_, IT Revolution, 2019.][Cara menyusun tim supaya Hukum Conway bekerja untuk Anda, bukan melawan Anda.]

== Desain domain dan sistem terdistribusi

#entri[Eric Evans, _Domain-Driven Design_, Addison-Wesley, 2003.][Buku asli DDD. Bagian tentang desain strategis (bagian IV) adalah bagian yang paling sering dilewatkan dan paling berharga.]
#entri[Martin Kleppmann, _Designing Data-Intensive Applications_, O'Reilly, 2017.][Penjelasan terbaik tentang replikasi, partisi, transaksi, dan konsistensi. Wajib dibaca setelah Bagian III.]
#entri[Sam Newman, _Building Microservices_, edisi ke-2, O'Reilly, 2021.][Panduan menyeluruh tentang _microservices_, termasuk kapan sebaiknya tidak memakainya.]
#entri[Sam Newman, _Monolith to Microservices_, O'Reilly, 2019.][Pola migrasi bertahap seperti Strangler Fig dan _branch by abstraction_, dengan banyak contoh.]
#entri[Gregor Hohpe dan Bobby Woolf, _Enterprise Integration Patterns_, Addison-Wesley, 2003.][Katalog pola _messaging_ yang masih relevan untuk sistem berbasis _event_ masa kini.]
#entri[Michael T. Nygard, _Release It!_, edisi ke-2, Pragmatic Bookshelf, 2018.][Sumber pola Circuit Breaker dan Bulkhead, ditulis dari pengalaman insiden produksi.]

== Operasional dan keandalan

#entri[Betsy Beyer, Chris Jones, Jennifer Petoff, dan Niall Richard Murphy (ed.), _Site Reliability Engineering_, O'Reilly, 2016.][Asal-usul SLO dan _error budget_. Bisa dibaca gratis di sre.google/books.]
#entri[Betsy Beyer dkk. (ed.), _The Site Reliability Workbook_, O'Reilly, 2018.][Pendamping praktis buku di atas, termasuk cara membuat alert berbasis _burn rate_.]
#entri[Charity Majors, Liz Fong-Jones, dan George Miranda, _Observability Engineering_, O'Reilly, 2022.][Cara berpikir tentang observabilitas di luar dasbor dan metrik.]

== Sistem AI

#entri[Chip Huyen, _AI Engineering_, O'Reilly, 2025.][Gambaran menyeluruh tentang membangun aplikasi di atas _foundation model_, termasuk evaluasi dan optimasi.]
#entri[Chip Huyen, _Designing Machine Learning Systems_, O'Reilly, 2022.][Untuk sisi ML klasik: data, fitur, _serving_, dan pemantauan model.]
#entri[Anthropic, "Building effective agents", Desember 2024.][Pembedaan workflow dan _agent_ serta pola-pola yang dipakai di #bab(20).]
#entri[OWASP, _Top 10 for LLM Applications_, 2025.][Daftar risiko keamanan aplikasi LLM yang dibahas di #bab(22). Tersedia di genai.owasp.org.]

== Makalah yang dirujuk

#entri[Patrick Lewis dkk., "Retrieval-Augmented Generation for Knowledge-Intensive NLP Tasks", NeurIPS 2020 (arXiv:2005.11401).][Makalah yang memperkenalkan istilah RAG.]
#entri[Shunyu Yao dkk., "ReAct: Synergizing Reasoning and Acting in Language Models", 2022 (arXiv:2210.03629).][Pola bernalar dan bertindak bergantian yang menjadi dasar banyak _agent_.]
#entri[Lianmin Zheng dkk., "Judging LLM-as-a-Judge with MT-Bench and Chatbot Arena", 2023 (arXiv:2306.05685).][Studi tentang LLM sebagai penilai, termasuk bias-biasnya.]
#entri[Shahul Es dkk., "Ragas: Automated Evaluation of Retrieval Augmented Generation", 2023 (arXiv:2309.15217).][Metrik evaluasi RAG seperti _faithfulness_ dan relevansi konteks.]
#entri[Kai Greshake dkk., "Not what you've signed up for: Compromising Real-World LLM-Integrated Applications with Indirect Prompt Injection", 2023 (arXiv:2302.12173).][Makalah yang memetakan _prompt injection_ tidak langsung.]
#entri[Woosuk Kwon dkk., "Efficient Memory Management for Large Language Model Serving with PagedAttention", 2023 (arXiv:2309.06180).][Dasar teknis vLLM.]
#entri[Edward J. Hu dkk., "LoRA: Low-Rank Adaptation of Large Language Models", 2021 (arXiv:2106.09685).][Teknik _fine-tuning_ hemat memori yang dibahas di #bab(24).]
#entri[Darren Edge dkk., "From Local to Global: A Graph RAG Approach to Query-Focused Summarization", 2024 (arXiv:2404.16130).][Makalah GraphRAG.]
#entri[Leslie Lamport, "Time, Clocks, and the Ordering of Events in a Distributed System", _Communications of the ACM_, 1978.][Makalah pendek yang memperkenalkan jam logis. Masih layak dibaca langsung.]
#entri[David L. Parnas, "On the Criteria To Be Used in Decomposing Systems into Modules", _Communications of the ACM_, 1972.][Asal-usul _information hiding_.]
#entri[Melvin E. Conway, "How Do Committees Invent?", _Datamation_, 1968.][Makalah asal Hukum Conway.]

== Situs dan artikel

#entri[martinfowler.com][Artikel tentang _microservices_ (bersama James Lewis, 2014), _event-driven_ (2017), Strangler Fig, dan banyak pola lain yang dirujuk di buku ini.]
#entri[Michael Nygard, "Documenting Architecture Decisions", 2011.][Tulisan asli tentang ADR. Templat dan perkakas pendukungnya dikumpulkan di adr.github.io.]
#entri[c4model.com dan arc42.org][Rujukan resmi model C4 dan templat dokumentasi arc42.]
#entri[Marc Brooker, "Exponential Backoff And Jitter", AWS Architecture Blog, 2015.][Simulasi sederhana yang menunjukkan mengapa _jitter_ penting saat _retry_.]
#entri[Adam Wiggins, The Twelve-Factor App, 12factor.net, 2011.][Prinsip konfigurasi dan proses untuk aplikasi yang dirilis ke awan.]
#entri[NIST SP 800-207, _Zero Trust Architecture_, 2020.][Definisi dan komponen arsitektur _zero trust_.]
#entri[modelcontextprotocol.io][Spesifikasi dan dokumentasi Model Context Protocol.]
