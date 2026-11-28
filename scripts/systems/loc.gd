class_name Loc
extends RefCounted
## Idioma do jogo. O texto-fonte é o português: cada frase em português é a chave da
## tradução (gettext), e as outras línguas ficam em res://i18n/<língua>.po.
## Labels e Label3D com texto fixo se traduzem sozinhos; texto montado no código passa
## por Loc.t() (ou tr()) ANTES de entrar o "%" com os valores.
## Para ver o que ainda falta traduzir: python tools/i18n/check_po.py

## Línguas que o jogo oferece, na ordem do seletor das opções.
const LANGUAGES := [["pt_BR", "PORTUGUÊS"], ["en", "ENGLISH"]]


static func t(text: String) -> String:
	return TranslationServer.translate(text)


## Traduz e preenche: Loc.f("Dia %d", [3]).
static func f(text: String, args: Variant) -> String:
	return TranslationServer.translate(text) % args


static func is_en() -> bool:
	return TranslationServer.get_locale().begins_with("en")


## Língua que combina com o sistema: português para quem usa português, inglês para o resto.
static func system_default() -> String:
	return "pt_BR" if OS.get_locale_language() == "pt" else "en"


static func apply(lang: String) -> void:
	TranslationServer.set_locale(lang if lang != "" else system_default())


## "uma cerveja" / "a beer": o artigo de cada bebida na língua atual.
static func article(bev: BeverageData) -> String:
	if is_en():
		return "an" if "aeiou".contains(bev.local_name().left(1).to_lower()) else "a"
	return bev.article


## Dinheiro no formato da língua: "R$ 12,00" / "R$ 12.00".
static func money(value: int) -> String:
	return ("R$ %d.00" if is_en() else "R$ %d,00") % value
