CC      = gcc
CFLAGS  = -O2 -Wall -Wextra
LDFLAGS = -lm
TARGET  = cheetah.exe

.PHONY: all clean

all: $(TARGET)

$(TARGET): cheetah.c CHEETAH.I
	$(CC) $(CFLAGS) cheetah.c $(LDFLAGS) -o $(TARGET)

clean:
	if exist $(TARGET) del /Q $(TARGET)
