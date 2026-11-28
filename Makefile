AS = as
LD = ld

.PHONY: all test demo clean
all: rle

rle: rle.o
	$(LD) -o rle rle.o

rle.o: rle.s
	$(AS) --64 -o rle.o rle.s

test: rle
	python3 testes/testar.py

demo: rle
	bash demonstracao.sh

clean:
	rm -f rle rle.o
