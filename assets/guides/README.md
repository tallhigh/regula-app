# Rehber yazıları

Uygulama bu klasördeki yazıları cihazdan okur. Yazılar yalnızca Türkçe ve İngilizcedir. Hekim onayı olmadan başka dile çevrilmez.

Dosya yolu `{dil}/{slug}.md`. İki dilde aynı slug kullanılır. Dil ve slug dosya yolundan okunur, ön bilgide yinelenmez.

## Sıra

| Sıra | Slug | Listedeki yeri |
|---|---|---|
| 1 | `irregular-cycles` | Öne çıkan kart |
| 2 | `pcos-what-to-log` | Durumlar |
| 3 | `pmdd-and-pms` | Durumlar |
| 4 | `endometriosis-pain-diary` | Durumlar |
| 5 | `migraine-and-cycle` | Durumlar |

## Ön bilgi (YAML)

On dosyada alan adları ve sırası aynıdır.

| Alan | Tür | Açıklama |
|---|---|---|
| `title` | metin | Liste ve yazı başlığı. Gövdede yinelenmez. |
| `summary` | metin | Öne çıkan karttaki kısa özet. |
| `reading_minutes` | tam sayı | Gövde kelime sayısı / 200, yukarı yuvarlanır. |
| `sources` | liste | Kaynak kartları. Kaynak sayısı listenin uzunluğudur. |
| `sources[].id` | metin | `docs/guides-sources.md` ile eşleşen anahtar. |
| `sources[].label` | metin | Kaynak kartının ilk satırı. |
| `sources[].citation` | metin | Kaynak kartının ikinci satırı. |
| `sources[].url` | metin | DOI veya kurum sayfası. |
| `reviewed_by` | metin veya boş | Onaylayan hekim. Yalnızca RG-26 doldurur. |
| `reviewed_at` | `YYYY-MM-DD` veya boş | Onay tarihi. Yalnızca RG-26 doldurur. |

`reviewed_by` veya `reviewed_at` boşsa yazı taslaktır ve yayın derlemesine girmez.

## Gövde

Kullanılan Markdown: `##` başlık, paragraf, `- ` liste, `**kalın**`. Bağlantı, görsel, tablo ve HTML yoktur.

Her yazıda şu iki başlık birebir bulunur:

- Türkçe: `Ne zaman doktora gitmeli?` ve `Neyi kaydetmek işe yarar?`
- İngilizce: `When should you see a doctor?` ve `What is useful to log?`
