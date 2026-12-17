// Das pdf-Paket exportiert die Grundtypen für eigene Verschlüsselung nicht
// öffentlich, stellt aber die abstrakte Klasse PdfEncryption bereit.
// ignore_for_file: implementation_imports

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/src/pdf/format/bool.dart';
import 'package:pdf/src/pdf/format/dict.dart';
import 'package:pdf/src/pdf/format/num.dart';
import 'package:pdf/src/pdf/format/object_base.dart';
import 'package:pdf/src/pdf/format/string.dart';
import 'package:pointycastle/export.dart';

/// PDF-Passwortschutz nach ISO 32000-2 („Standard Security Handler“,
/// Revision 6, AES-256 / AESV3).
///
/// Ein zufälliger 256-Bit-Dateischlüssel verschlüsselt alle Strings und
/// Streams (AES-256-CBC, zufälliger IV, PKCS#7). Der Schlüssel selbst wird
/// mit dem aus dem Passwort abgeleiteten Schlüssel (Algorithmus 2.B)
/// verschlüsselt in /UE bzw. /OE abgelegt.
class PdfAes256Encryption extends PdfEncryption {
  PdfAes256Encryption(
    super.pdfDocument, {
    required String userPassword,
    String? ownerPassword,
    Random? random,
  }) : _random = random ?? Random.secure() {
    _fileKey = _randomBytes(32);
    final user = _password(userPassword);
    // Ohne eigenes Besitzerpasswort ein zufälliges verwenden, damit niemand
    // ohne das Benutzerpasswort an den Schlüssel kommt.
    final owner = _password(ownerPassword ?? base64Encode(_randomBytes(24)));

    final uValidationSalt = _randomBytes(8);
    final uKeySalt = _randomBytes(8);
    final u = _concat([hash2B(user, uValidationSalt, null), uValidationSalt, uKeySalt]);
    final ue = _aesCbcNoPadding(hash2B(user, uKeySalt, null), Uint8List(16), _fileKey);

    final oValidationSalt = _randomBytes(8);
    final oKeySalt = _randomBytes(8);
    final o = _concat([hash2B(owner, oValidationSalt, u), oValidationSalt, oKeySalt]);
    final oe = _aesCbcNoPadding(hash2B(owner, oKeySalt, u), Uint8List(16), _fileKey);

    // Alle Rechte erlaubt (Drucken, Kopieren …); der Schutz ist das Öffnen.
    const permissions = -4;
    final perms = Uint8List(16)
      ..buffer.asByteData().setInt32(0, permissions, Endian.little)
      ..setRange(4, 8, [0xFF, 0xFF, 0xFF, 0xFF])
      ..[8] =
          0x54 // 'T': Metadaten werden verschlüsselt
      ..setRange(9, 12, ascii.encode('adb'))
      ..setRange(12, 16, _randomBytes(4));
    final permsEnc = _aesEcbBlock(_fileKey, perms);

    PdfString bin(Uint8List b) => PdfString(b, format: PdfStringFormat.binary, encrypted: false);

    params
      ..['/Filter'] = const PdfName('/Standard')
      ..['/V'] = const PdfNum(5)
      ..['/R'] = const PdfNum(6)
      ..['/Length'] = const PdfNum(256)
      ..['/P'] = const PdfNum(permissions)
      ..['/O'] = bin(o)
      ..['/U'] = bin(u)
      ..['/OE'] = bin(oe)
      ..['/UE'] = bin(ue)
      ..['/Perms'] = bin(permsEnc)
      ..['/EncryptMetadata'] = const PdfBool(true)
      ..['/CF'] = PdfDict({
        '/StdCF': PdfDict({
          '/AuthEvent': const PdfName('/DocOpen'),
          '/CFM': const PdfName('/AESV3'),
          '/Length': const PdfNum(32),
        }),
      })
      ..['/StmF'] = const PdfName('/StdCF')
      ..['/StrF'] = const PdfName('/StdCF');
  }

  final Random _random;
  late final Uint8List _fileKey;

  @override
  Uint8List encrypt(Uint8List input, PdfObjectBase object) {
    final iv = _randomBytes(16);
    final padLen = 16 - input.length % 16;
    final padded = Uint8List(input.length + padLen)
      ..setRange(0, input.length, input)
      ..fillRange(input.length, input.length + padLen, padLen);
    return _concat([iv, _aesCbcNoPadding(_fileKey, iv, padded)]);
  }

  Uint8List _randomBytes(int n) =>
      Uint8List.fromList(List.generate(n, (_) => _random.nextInt(256)));

  /// Passwort als UTF-8, höchstens 127 Bytes (ISO 32000-2, 7.6.4.3.3).
  static Uint8List _password(String pw) {
    final bytes = utf8.encode(pw);
    return Uint8List.fromList(bytes.length > 127 ? bytes.sublist(0, 127) : bytes);
  }

  /// Algorithmus 2.B aus ISO 32000-2: gehärteter Hash aus Passwort, Salz und
  /// (beim Besitzerpasswort) den 48 Bytes von /U.
  static Uint8List hash2B(Uint8List password, Uint8List salt, Uint8List? userKey) {
    final u = userKey ?? Uint8List(0);
    var k = SHA256Digest().process(_concat([password, salt, u]));
    var round = 0;
    while (true) {
      final block = _concat([password, k, u]);
      final k1 = Uint8List(block.length * 64);
      for (var i = 0; i < 64; i++) {
        k1.setRange(i * block.length, (i + 1) * block.length, block);
      }
      final e = _aesCbcNoPadding(k.sublist(0, 16), k.sublist(16, 32), k1);
      var sum = 0;
      for (var i = 0; i < 16; i++) {
        sum += e[i];
      }
      k = switch (sum % 3) {
        0 => SHA256Digest().process(e),
        1 => SHA384Digest().process(e),
        _ => SHA512Digest().process(e),
      };
      round++;
      if (round >= 64 && e.last <= round - 32) break;
    }
    return k.sublist(0, 32);
  }

  static Uint8List _aesCbcNoPadding(Uint8List key, Uint8List iv, Uint8List data) {
    assert(data.length % 16 == 0);
    final cipher = CBCBlockCipher(AESEngine())..init(true, ParametersWithIV(KeyParameter(key), iv));
    final out = Uint8List(data.length);
    for (var off = 0; off < data.length; off += 16) {
      cipher.processBlock(data, off, out, off);
    }
    return out;
  }

  static Uint8List _aesEcbBlock(Uint8List key, Uint8List block) {
    final aes = AESEngine()..init(true, KeyParameter(key));
    final out = Uint8List(16);
    aes.processBlock(block, 0, out, 0);
    return out;
  }

  static Uint8List _concat(List<Uint8List> parts) {
    final out = BytesBuilder(copy: false);
    for (final p in parts) {
      out.add(p);
    }
    return out.toBytes();
  }
}
