'use strict';

const { Contract } = require('fabric-contract-api');

// Organisasi (MSP ID di test network)
const ORG_KOPERASI = 'Org1MSP';
const ORG_ROASTER = 'Org2MSP';
const ORG_LAB = 'Org3MSP';

// Batas aturan bisnis
const BATAS_KADAR_AIR = 12.5;        // R4: SNI 01-2907-2008
const BATAS_NILAI_CACAT = 44;        // R4: batas atas mutu 3
const MIN_RASIO_BERAT = 0.98;        // R6: berat terima >= 98% berat kirim
const MAKS_KENAIKAN_KADAR_AIR = 1.0; // R6: kenaikan kadar air saat tiba <= 1 poin

const STATUS_FINAL = ['GAGAL_UJI', 'DITOLAK', 'DIBAYAR'];

class KopiContract extends Contract {
    constructor() {
        super('KopiContract');
    }

    // ---------- fungsi bantu (diawali "_" = tidak bisa dipanggil dari luar) ----------

    // R1: hanya organisasi yang berhak boleh memanggil fungsi tulis
    _cekPeran(ctx, mspDiizinkan, namaFungsi) {
        const msp = ctx.clientIdentity.getMSPID();
        if (msp !== mspDiizinkan) {
            throw new Error(`[R1] ${namaFungsi} hanya boleh dipanggil ${mspDiizinkan}, pemanggil: ${msp}`);
        }
    }

    // R8 + syarat status asal (R5, R7, dan urutan proses)
    _cekStatus(lot, statusAsal, namaFungsi, kodeAturan) {
        if (STATUS_FINAL.includes(lot.status)) {
            throw new Error(`[R8] Lot ${lot.idLot} berstatus final ${lot.status}, tidak dapat diubah`);
        }
        if (lot.status !== statusAsal) {
            throw new Error(`[${kodeAturan}] ${namaFungsi} butuh status ${statusAsal}, status lot ${lot.idLot} saat ini ${lot.status}`);
        }
    }

    // R3: angka harus valid (lebih dari 0, atau boleh 0 bila bolehNol = true)
    _angka(nilai, nama, bolehNol) {
        const n = Number(nilai);
        if (!Number.isFinite(n) || n < 0 || (!bolehNol && n === 0)) {
            throw new Error(`[R3] ${nama} harus berupa angka ${bolehNol ? '>= 0' : '> 0'}, diterima: ${nilai}`);
        }
        return n;
    }

    async _ambilLot(ctx, idLot) {
        const data = await ctx.stub.getState(idLot);
        if (!data || data.length === 0) {
            throw new Error(`Lot ${idLot} tidak ditemukan`);
        }
        return JSON.parse(data.toString());
    }

    async _simpan(ctx, lot, namaEvent) {
        const buffer = Buffer.from(JSON.stringify(lot));
        await ctx.stub.putState(lot.idLot, buffer);
        ctx.stub.setEvent(namaEvent, buffer);
        return JSON.stringify(lot);
    }

    // ---------- fungsi tulis ----------

    // Koperasi mendaftarkan lot baru
    async DaftarLot(ctx, idLot, asalKebun, varietas, prosesPascapanen, beratKirim, hargaPerKg) {
        this._cekPeran(ctx, ORG_KOPERASI, 'DaftarLot');

        const sudahAda = await ctx.stub.getState(idLot);
        if (sudahAda && sudahAda.length > 0) {
            throw new Error(`[R2] Lot ${idLot} sudah terdaftar`);
        }

        const lot = {
            idLot,
            asalKebun,
            varietas,
            prosesPascapanen,
            beratKirim: this._angka(beratKirim, 'beratKirim', false),
            hargaPerKg: this._angka(hargaPerKg, 'hargaPerKg', false),
            kadarAirUji: null,
            nilaiCacat: null,
            hashDokumenUji: '',
            beratTerima: null,
            kadarAirTerima: null,
            totalBayar: null,
            status: 'TERDAFTAR',
        };
        return this._simpan(ctx, lot, 'LotTerdaftar');
    }

    // Lab mencatat hasil uji mutu
    async CatatHasilUji(ctx, idLot, kadarAir, nilaiCacat, hashDokumenUji) {
        this._cekPeran(ctx, ORG_LAB, 'CatatHasilUji');
        const lot = await this._ambilLot(ctx, idLot);
        this._cekStatus(lot, 'TERDAFTAR', 'CatatHasilUji', 'R4');

        lot.kadarAirUji = this._angka(kadarAir, 'kadarAir', false);
        lot.nilaiCacat = this._angka(nilaiCacat, 'nilaiCacat', true);
        lot.hashDokumenUji = hashDokumenUji;

        // R4: lulus jika kadar air <= 12,5% dan nilai cacat <= 44
        const lulus = lot.kadarAirUji <= BATAS_KADAR_AIR && lot.nilaiCacat <= BATAS_NILAI_CACAT;
        lot.status = lulus ? 'LULUS_UJI' : 'GAGAL_UJI';
        return this._simpan(ctx, lot, 'HasilUjiDicatat');
    }

    // Koperasi mengirim lot
    async KirimLot(ctx, idLot) {
        this._cekPeran(ctx, ORG_KOPERASI, 'KirimLot');
        const lot = await this._ambilLot(ctx, idLot);
        this._cekStatus(lot, 'LULUS_UJI', 'KirimLot', 'R5'); // R5: hanya lot LULUS_UJI
        lot.status = 'DIKIRIM';
        return this._simpan(ctx, lot, 'LotDikirim');
    }

    // Roaster menerima lot (timbang + ukur kadar air)
    async TerimaLot(ctx, idLot, beratTerima, kadarAirTerima) {
        this._cekPeran(ctx, ORG_ROASTER, 'TerimaLot');
        const lot = await this._ambilLot(ctx, idLot);
        this._cekStatus(lot, 'DIKIRIM', 'TerimaLot', 'R6');

        lot.beratTerima = this._angka(beratTerima, 'beratTerima', false);
        lot.kadarAirTerima = this._angka(kadarAirTerima, 'kadarAirTerima', false);

        // R6: berat terima >= 98% berat kirim DAN kenaikan kadar air <= 1 poin
        const beratOk = lot.beratTerima >= MIN_RASIO_BERAT * lot.beratKirim;
        const kenaikan = lot.kadarAirTerima - lot.kadarAirUji;
        const kadarAirOk = kenaikan <= MAKS_KENAIKAN_KADAR_AIR + 1e-9;

        if (beratOk && kadarAirOk) {
            lot.status = 'DITERIMA';
            return this._simpan(ctx, lot, 'LotDiterima');
        }
        lot.status = 'DITOLAK';
        return this._simpan(ctx, lot, 'LotDitolak');
    }

    // Roaster membayar lot; total dihitung kontrak (R7)
    async BayarLot(ctx, idLot) {
        this._cekPeran(ctx, ORG_ROASTER, 'BayarLot');
        const lot = await this._ambilLot(ctx, idLot);
        this._cekStatus(lot, 'DITERIMA', 'BayarLot', 'R7'); // R7: hanya lot DITERIMA
        lot.totalBayar = Math.round(lot.beratTerima * lot.hargaPerKg);
        lot.status = 'DIBAYAR';
        return this._simpan(ctx, lot, 'LotDibayar');
    }

    // ---------- fungsi baca ----------

    async BacaLot(ctx, idLot) {
        const lot = await this._ambilLot(ctx, idLot);
        return JSON.stringify(lot);
    }

    async RiwayatLot(ctx, idLot) {
        const iterator = await ctx.stub.getHistoryForKey(idLot);
        const riwayat = [];
        let hasil = await iterator.next();
        while (!hasil.done) {
            const r = hasil.value;
            const detik = r.timestamp && r.timestamp.seconds !== undefined
                ? Number(r.timestamp.seconds.low !== undefined ? r.timestamp.seconds.low : r.timestamp.seconds)
                : null;
            riwayat.push({
                txId: r.txId,
                waktu: detik !== null ? new Date(detik * 1000).toISOString() : null,
                data: r.value && r.value.length > 0 ? JSON.parse(r.value.toString('utf8')) : null,
            });
            hasil = await iterator.next();
        }
        await iterator.close();
        return JSON.stringify(riwayat);
    }
}

module.exports = KopiContract;