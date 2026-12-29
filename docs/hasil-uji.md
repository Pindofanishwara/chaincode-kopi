# Hasil Skenario Uji Chaincode Kopi

Dijalankan: 2026-12-29 11:22:09 · akhiran ID lot: 112209

| No | Skenario | Jenis | Pemanggil | Hasil yang diharapkan | Hasil aktual | Lulus |
|---|---|---|---|---|---|---|
| 1 | Daftar lot LOT001-112209 (100 kg, Rp95.000/kg) | Normal | Koperasi (Org1) | status TERDAFTAR | status TERDAFTAR | LULUS |
| 2 | Uji mutu LOT001-112209 (kadar air 11%, cacat 20) | Normal | Lab (Org3) | status LULUS_UJI | status LULUS_UJI | LULUS |
| 3 | Kirim LOT001-112209 | Normal | Koperasi (Org1) | status DIKIRIM | status DIKIRIM | LULUS |
| 4 | Terima LOT001-112209 (99 kg, kadar air 11,5%) | Normal | Roaster (Org2) | status DITERIMA | status DITERIMA | LULUS |
| 5 | Bayar LOT001-112209 (total = 99 x 95.000) | Normal | Roaster (Org2) | status DIBAYAR | status DIBAYAR, totalBayar 9405000 | LULUS |
| 6 | Lihat riwayat LOT001-112209 | Normal | Koperasi (Org1) | 5 transaksi tercatat | 5 transaksi tercatat | LULUS |
| 7 | Roaster mencoba DaftarLot | Penolakan | Roaster (Org2) | ditolak [R1] | ditolak: [R1] DaftarLot hanya boleh dipanggil Org1MSP, pemanggil: Org2MSP | LULUS |
| 8 | Koperasi mencoba CatatHasilUji | Penolakan | Koperasi (Org1) | ditolak [R1] | ditolak: [R1] CatatHasilUji hanya boleh dipanggil Org3MSP, pemanggil: Org1MSP | LULUS |
| 9 | Daftar ulang ID LOT001-112209 | Penolakan | Koperasi (Org1) | ditolak [R2] | ditolak: [R2] Lot LOT001-112209 sudah terdaftar | LULUS |
| 10 | Daftar lot dengan berat 0 kg | Penolakan | Koperasi (Org1) | ditolak [R3] | ditolak: [R3] beratKirim harus berupa angka > 0, diterima: 0 | LULUS |
| 11 | Uji mutu LOT002-112209 (kadar air 14%) | Hasil tolak | Lab (Org3) | status GAGAL_UJI | status GAGAL_UJI | LULUS |
| 12 | Kirim LOT002-112209 yang gagal uji | Penolakan | Koperasi (Org1) | ditolak [R8] | ditolak: [R8] Lot LOT002-112209 berstatus final GAGAL_UJI, tidak dapat diubah | LULUS |
| 13 | Kirim LOT004-112209 yang belum diuji | Penolakan | Koperasi (Org1) | ditolak [R5] | ditolak: [R5] KirimLot butuh status LULUS_UJI, status lot LOT004-112209 saat ini TERDAFTAR | LULUS |
| 14 | Bayar LOT003-112209 yang masih DIKIRIM | Penolakan | Roaster (Org2) | ditolak [R7] | ditolak: [R7] BayarLot butuh status DITERIMA, status lot LOT003-112209 saat ini DIKIRIM | LULUS |
| 15 | Terima LOT003-112209 dengan berat 95 kg (susut 5%) | Hasil tolak | Roaster (Org2) | status DITOLAK | status DITOLAK | LULUS |
| 16 | Terima LOT005-112209 dengan kadar air naik ke 13,2% | Hasil tolak | Roaster (Org2) | status DITOLAK | status DITOLAK | LULUS |

**Ringkasan:** 16 dari 16 skenario lulus.
