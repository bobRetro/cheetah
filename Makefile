DASM    ?= ..\Dasm\dasm.exe
PYTHON  ?= python
CC       = gcc
CFLAGS   = -O2 -Wall -Wextra
LDFLAGS  = -lm

TARGET   = cheetah.exe
ASM_SRC  = cheetah.s
ROM_BIN  = cheetah.bin
INC_FILE = cheetah.i

.PHONY: all exe test clean

all: $(TARGET)

exe:
	$(CC) $(CFLAGS) cheetah.c $(LDFLAGS) -o $(TARGET)

$(ROM_BIN): $(ASM_SRC)
	$(DASM) $(ASM_SRC) -f3 -o$(ROM_BIN)

$(INC_FILE): $(ROM_BIN)
	$(PYTHON) -c "d=open('$(ROM_BIN)','rb').read(); assert len(d)==2048, f'Expected 2048 bytes, got {len(d)}'; n=len(d)//256; pages=[d[i*256:(i+1)*256] for i in range(n)]; open('$(INC_FILE)','w').write(f'unsigned int cheetah[{n}][256]=\n{{\n'+',\n'.join(' {\n'+',\n'.join('  '+','.join(f'0x{b:02x}' for b in p[r:r+16]) for r in range(0,256,16))+'\n }' for p in pages)+'\n};\n')"

$(TARGET): cheetah.c $(INC_FILE)
	$(CC) $(CFLAGS) cheetah.c $(LDFLAGS) -o $(TARGET)

clean:
	if exist $(TARGET) del /Q $(TARGET)
	if exist $(ROM_BIN) del /Q $(ROM_BIN)

test: $(TARGET)
	.\$(TARGET) "roms\Chopper Command.bin" "wav\chopper command.wav" s
	$(PYTHON) ".agents\skills\compare_file\scripts\compare_files.py" "wav\chopper command.wav" "wav\chopper command_reference.wav"
	.\$(TARGET) "roms\Dragster.bin" "wav\dragster.wav" s
	$(PYTHON) ".agents\skills\compare_file\scripts\compare_files.py" "wav\dragster.wav" "wav\dragster_reference.wav"
	.\$(TARGET) "roms\Okie Dokie (Older) (PD).a26" "wav\Okie Dokie (Older) (PD).wav" s
	$(PYTHON) ".agents\skills\compare_file\scripts\compare_files.py" "wav\Okie Dokie (Older) (PD).wav" "wav\Okie Dokie (Older) (PD)_reference.wav"
