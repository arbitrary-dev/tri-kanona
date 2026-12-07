.PHONY: all clean text.pdf

VERSION := 1.8.2

all: standalone booklet
	cp standalone.pdf tri-kanona-$(VERSION).pdf
	cp booklet.pdf    tri-kanona-$(VERSION)b.pdf

text.pdf: text.tex
	lualatex "\relax                \
		\def\Version{$(VERSION)}     \
		\def\WithMarks{$(WITH_MARKS)} \
		\input{$<}"

standalone: text.tex
	$(MAKE) WITH_MARKS=0 text.pdf
	mv text.pdf $@.pdf

booklet: text.tex
	$(MAKE) WITH_MARKS=1 text.pdf

	pdfjam --outfile rotated.pdf --angle 180 --fitpaper true text.pdf

	pdfjam --nup 3x2 --outfile raw.pdf  \
		--paper a4 --no-landscape  \
		--delta "2mm -2mm"         \
		rotated.pdf     1,6,5  \
		text.pdf     2,3,4  \
		rotated.pdf   7,12,11  \
		text.pdf    8,9,10  \
		rotated.pdf  13,18,17  \
		text.pdf  14,15,16  \
		rotated.pdf  19,24,23  \
		text.pdf  20,21,22

	# Normalize margins
	./set-1cm-margin.sh raw.pdf $@.pdf

	# Update versions for latest PDF downloads
	sed -i -E "s/[0-9]+\.[0-9]+(\.[0-9]+|)/$(VERSION)/g" README.md

clean:
	rm -f *.log *.aux *.out {text,rotated,standalone,raw,booklet}.pdf
