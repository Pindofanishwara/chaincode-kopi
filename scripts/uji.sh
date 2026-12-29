#!/usr/bin/env bash
# Menjalankan skenario uji chaincode kopi dan mencatat hasilnya.
# Pakai: bash scripts/uji.sh
# Hasil tersimpan di hasil-uji.md (tabel siap tempel ke Bab 6).

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TN="${TN:-$REPO_DIR/fabric-samples/test-network}"
HASIL="${HASIL:-$REPO_DIR/hasil-uji.md}"
CC=kopi
CH=mychannel
RUN="${RUN:-$(date +%H%M%S)}"   # akhiran ID lot supaya script bisa dijalankan berulang

cd "$TN" || { echo "Folder test-network tidak ditemukan: $TN"; exit 1; }
export PATH="${PWD}/../bin:$PATH"
export FABRIC_CFG_PATH="${PWD}/../config/"
export CORE_PEER_TLS_ENABLED=true
. scripts/envVar.sh

NAMA_ORG=([1]="Koperasi (Org1)" [2]="Roaster (Org2)" [3]="Lab (Org3)")
NO=0; LULUS=0; TIDAK=0

pakai_org() { setGlobals "$1" > /dev/null 2>&1; }

invoke() { # $1 = nomor org, $2 = JSON fungsi
  pakai_org "$1"
  peer chaincode invoke -o localhost:7050 --ordererTLSHostnameOverride orderer.example.com \
    --tls --cafile "$ORDERER_CA" -C "$CH" -n "$CC" \
    --peerAddresses localhost:7051 --tlsRootCertFiles "$PEER0_ORG1_CA" \
    --peerAddresses localhost:9051 --tlsRootCertFiles "$PEER0_ORG2_CA" \
    -c "$2" --waitForEvent 2>&1
}

query() { # baca lewat peer Org1
  pakai_org 1
  peer chaincode query -C "$CH" -n "$CC" -c "$1" 2>&1
}

fn() { # fn NamaFungsi arg1 arg2 ... -> JSON
  local f="$1"; shift
  local args="" a
  for a in "$@"; do args+="\"$a\","; done
  echo "{\"function\":\"$f\",\"Args\":[${args%,}]}"
}

ambil() { # ambil "<json>" namaField
  echo "$1" | grep -o "\"$2\":[^,}]*" | head -1 | cut -d: -f2 | tr -d '"'
}

catat() { # no, skenario, jenis, pemanggil, harapan, aktual, lulus
  echo "| $1 | $2 | $3 | $4 | $5 | $6 | $7 |" >> "$HASIL"
  printf '%-3s %-6s %s\n      harapan: %s\n      aktual : %s\n\n' "$1" "[$7]" "$2" "$5" "$6"
  if [ "$7" = "LULUS" ]; then LULUS=$((LULUS+1)); else TIDAK=$((TIDAK+1)); fi
}

persiapan() { # langkah pendukung, tidak dinilai
  local out; out=$(invoke "$1" "$2")
  if [ $? -ne 0 ]; then echo "!! Persiapan gagal: $2"; echo "$out" | tail -2; fi
}

# Skenario yang harus sukses dan menghasilkan status tertentu
uji_sukses() { # skenario, jenis, org, json, idLot, statusHarapan
  NO=$((NO+1))
  local out rc data st
  out=$(invoke "$3" "$4"); rc=$?
  data=$(query "$(fn BacaLot "$5")")
  st=$(ambil "$data" status)
  local ket="status $st"
  [ -n "$(ambil "$data" totalBayar | grep -v null)" ] && ket+=", totalBayar $(ambil "$data" totalBayar)"
  if [ $rc -eq 0 ] && [ "$st" = "$6" ]; then
    catat "$NO" "$1" "$2" "${NAMA_ORG[$3]}" "status $6" "$ket" "LULUS"
  else
    catat "$NO" "$1" "$2" "${NAMA_ORG[$3]}" "status $6" "$ket $(echo "$out" | grep -o 'message:"[^"]*"' | head -1)" "TIDAK"
  fi
}

# Skenario yang harus ditolak chaincode dengan kode aturan tertentu
uji_ditolak() { # skenario, org, json, kodeAturan
  NO=$((NO+1))
  local out rc pesan
  out=$(invoke "$2" "$3"); rc=$?
  pesan=$(echo "$out" | grep -o 'message:"[^"]*"' | head -1 | sed 's/^message:"//; s/"$//')
  if [ $rc -ne 0 ] && echo "$pesan" | grep -q "\[$4\]"; then
    catat "$NO" "$1" "Penolakan" "${NAMA_ORG[$2]}" "ditolak [$4]" "ditolak: $pesan" "LULUS"
  else
    catat "$NO" "$1" "Penolakan" "${NAMA_ORG[$2]}" "ditolak [$4]" "rc=$rc ${pesan:-tidak ditolak}" "TIDAK"
  fi
}

# ---------------- mulai ----------------
L1="LOT001-$RUN"; L2="LOT002-$RUN"; L3="LOT003-$RUN"; L4="LOT004-$RUN"; L5="LOT005-$RUN"

{
  echo "# Hasil Skenario Uji Chaincode Kopi"
  echo
  echo "Dijalankan: $(date '+%Y-%m-%d %H:%M:%S') · akhiran ID lot: $RUN"
  echo
  echo "| No | Skenario | Jenis | Pemanggil | Hasil yang diharapkan | Hasil aktual | Lulus |"
  echo "|---|---|---|---|---|---|---|"
} > "$HASIL"

echo "=== Alur normal $L1 ==="
uji_sukses "Daftar lot $L1 (100 kg, Rp95.000/kg)" "Normal" 1 "$(fn DaftarLot "$L1" "Pangalengan, Bandung" "Arabika Sigararutang" "washed" 100 95000)" "$L1" TERDAFTAR
uji_sukses "Uji mutu $L1 (kadar air 11%, cacat 20)" "Normal" 3 "$(fn CatatHasilUji "$L1" 11.0 20 hash-sertifikat-001)" "$L1" LULUS_UJI
uji_sukses "Kirim $L1" "Normal" 1 "$(fn KirimLot "$L1")" "$L1" DIKIRIM
uji_sukses "Terima $L1 (99 kg, kadar air 11,5%)" "Normal" 2 "$(fn TerimaLot "$L1" 99 11.5)" "$L1" DITERIMA
uji_sukses "Bayar $L1 (total = 99 x 95.000)" "Normal" 2 "$(fn BayarLot "$L1")" "$L1" DIBAYAR

NO=$((NO+1))
riwayat=$(query "$(fn RiwayatLot "$L1")")
jml=$(echo "$riwayat" | grep -o '"txId"' | wc -l | tr -d ' ')
if [ "$jml" = "5" ]; then hasil=LULUS; else hasil=TIDAK; fi
catat "$NO" "Lihat riwayat $L1" "Normal" "${NAMA_ORG[1]}" "5 transaksi tercatat" "$jml transaksi tercatat" "$hasil"

echo "=== Penolakan hak akses dan validasi ==="
uji_ditolak "Roaster mencoba DaftarLot" 2 "$(fn DaftarLot "LOT099-$RUN" "Garut" "Arabika" "natural" 50 90000)" R1
uji_ditolak "Koperasi mencoba CatatHasilUji" 1 "$(fn CatatHasilUji "$L1" 11 10 hash-palsu)" R1
uji_ditolak "Daftar ulang ID $L1" 1 "$(fn DaftarLot "$L1" "Garut" "Arabika" "natural" 50 90000)" R2
uji_ditolak "Daftar lot dengan berat 0 kg" 1 "$(fn DaftarLot "LOT098-$RUN" "Garut" "Arabika" "natural" 0 90000)" R3

echo "=== Lot gagal uji $L2 ==="
persiapan 1 "$(fn DaftarLot "$L2" "Ciwidey, Bandung" "Arabika Ateng" "natural" 80 90000)"
uji_sukses "Uji mutu $L2 (kadar air 14%)" "Hasil tolak" 3 "$(fn CatatHasilUji "$L2" 14.0 30 hash-sertifikat-002)" "$L2" GAGAL_UJI
uji_ditolak "Kirim $L2 yang gagal uji" 1 "$(fn KirimLot "$L2")" R8

echo "=== Lot belum diuji $L4 ==="
persiapan 1 "$(fn DaftarLot "$L4" "Garut" "Arabika Lini S" "honey" 60 98000)"
uji_ditolak "Kirim $L4 yang belum diuji" 1 "$(fn KirimLot "$L4")" R5

echo "=== Lot susut berat $L3 ==="
persiapan 1 "$(fn DaftarLot "$L3" "Pangalengan, Bandung" "Arabika Sigararutang" "washed" 100 95000)"
persiapan 3 "$(fn CatatHasilUji "$L3" 11.0 15 hash-sertifikat-003)"
persiapan 1 "$(fn KirimLot "$L3")"
uji_ditolak "Bayar $L3 yang masih DIKIRIM" 2 "$(fn BayarLot "$L3")" R7
uji_sukses "Terima $L3 dengan berat 95 kg (susut 5%)" "Hasil tolak" 2 "$(fn TerimaLot "$L3" 95 11.2)" "$L3" DITOLAK

echo "=== Lot rusak saat transit $L5 ==="
persiapan 1 "$(fn DaftarLot "$L5" "Kertasari, Bandung" "Arabika Andungsari" "washed" 100 95000)"
persiapan 3 "$(fn CatatHasilUji "$L5" 11.0 15 hash-sertifikat-005)"
persiapan 1 "$(fn KirimLot "$L5")"
uji_sukses "Terima $L5 dengan kadar air naik ke 13,2%" "Hasil tolak" 2 "$(fn TerimaLot "$L5" 99 13.2)" "$L5" DITOLAK

{
  echo
  echo "**Ringkasan:** $LULUS dari $NO skenario lulus."
} >> "$HASIL"

echo "==========================================="
echo "Selesai: $LULUS dari $NO skenario lulus. Tabel: $HASIL"