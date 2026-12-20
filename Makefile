TYPST = typst compile --root . --font-path fonts
OUT = dist/software-architecture-for-ai-engineers.pdf

.PHONY: pdf lint code bab png halaman

pdf:
	@mkdir -p dist
	$(TYPST) book/main.typ $(OUT)

lint:
	python3 tools/lint_style.py book/chapters book/appendix book/front

code:
	python3 tools/check_code.py book

# make bab N=07  -> dist/bab-07.pdf
bab:
	@mkdir -p dist
	$(TYPST) --input bab=$(shell ls book/chapters/$(N)-*.typ | sed 's|book/||') book/_bab.typ dist/bab-$(N).pdf

# make png N=07  -> dist/png/bab-07-*.png
png:
	@mkdir -p dist/png
	$(TYPST) --input bab=$(shell ls book/chapters/$(N)-*.typ | sed 's|book/||') --ppi 100 book/_bab.typ "dist/png/bab-$(N)-{p}.png"

halaman:
	@python3 -c "import re,sys;d=open('$(OUT)','rb').read();print(len(re.findall(rb'/Type\s*/Page[^s]', d)),'halaman')"
