DASM    ?= ..\Dasm\dasm.exe
PYTHON  ?= python
CC       = gcc
CFLAGS   = -O2 -Wall -Wextra
LDFLAGS  = -lm

TARGET   = cheetah.exe
ASM_SRC  = cheetah.s
ROM_BIN  = cheetah.bin
INC_FILE = cheetah.i

.PHONY: all exe clean

all: $(TARGET)

exe:
	$(CC) $(CFLAGS) cheetah.c $(LDFLAGS) -o $(TARGET)

$(ROM_BIN): $(ASM_SRC)
	$(DASM) $(ASM_SRC) -f3 -o$(ROM_BIN)

$(INC_FILE): $(ROM_BIN)
	$(PYTHON) -c "d=open('$(ROM_BIN)','rb').read(); assert len(d)==1280, f'Expected 1280 bytes, got {len(d)}'; pages=[d[i*256:(i+1)*256] for i in range(5)]; open('$(INC_FILE)','w').write('unsigned int cheetah[5][256]=\n{\n'+',\n'.join(' {\n'+',\n'.join('  '+','.join(f'0x{b:02x}' for b in p[r:r+16]) for r in range(0,256,16))+'\n }' for p in pages)+'\n};\n')"

$(TARGET): cheetah.c $(INC_FILE)
	$(CC) $(CFLAGS) cheetah.c $(LDFLAGS) -o $(TARGET)

clean:
	if exist $(TARGET) del /Q $(TARGET)
	if exist $(ROM_BIN) del /Q $(ROM_BIN)
