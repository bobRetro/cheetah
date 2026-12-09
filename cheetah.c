/* makewav.c */
/*

          Written by Bob Colbert
          
          released to the public domain
          
          The author assumes no responsibility for any damage caused by the use or posession of
          this program.  USE AT YOUR OWN RISK!!!
          
*/

#include <stdio.h>
#include <string.h>
#include <math.h>
#include <stdlib.h>
#include "cheetah.i"

FILE *disk, *dest;
unsigned char buffer[260], start_byte;
unsigned int m,n;
float flength,flength2;
int i,j,k,p,cheetah_page, cheetah_page_count;

unsigned char zero_bit[80]={0x06,0x06,0x06,0x06,0x06,0xfc,0xfc,0xfc,0xfc,0xfc,'\0'};
unsigned char one_bit[80]={0x06,0x06,0x06,0x06,0x06,0x06,0x06,0x06,0xfc,0xfc,0xfc,0xfc,0xfc,0xfc,0xfc,0xfc,0xfc,'\0'};
unsigned char fast_zero_bit[10]={0x06,0x06,0x06,0xfc,0xfc,0xfc,'\0'};
unsigned char fast_one_bit[20]={0x06,0x06,0x06,0x06,0x06,0xfc,0xfc,0xfc,0xfc,0xfc,'\0'};
unsigned char header[80]={'R','I','F','F',0x80,0x80,0x80,0x80,'W','A','V','E','f','m','t',' ',0x10,0,0,0,1,0,1,0,0x44,0xac,0,0,0x44,0xac,0,0,1,0,8,0,'d','a','t','a',0,0,0,0,'\0' };

void put_zero_bit(void)
{
     fwrite(zero_bit,strlen((const char *)zero_bit),1,dest);
     flength = flength + strlen((const char *)zero_bit);
}

void put_one_bit(void)
{
     fwrite(one_bit,strlen((const char *)one_bit),1,dest);        
     flength = flength + strlen((const char *)one_bit);
}

void process_byte(unsigned char curr_byte)
{
     int p;

     for(p=0;p<8;p++) {
          if (curr_byte > 127)
               put_one_bit();
          else
               put_zero_bit();
          curr_byte = curr_byte<<1;
     }
}

void get_page(unsigned int page)
{
     printf("Loading game page %u",page);
     fseek(disk,(long) page * 256,SEEK_SET);
     fread(buffer,256,1,disk);
}

static unsigned int get_bank_base(unsigned int control_byte, int bank_num)
{
     static const int f000_bank[8] = {3, 1, 3, 1, 3, 2, 3, 2};
     static const int f800_bank[8] = {0, 0, 1, 3, 0, 0, 2, 3};
     unsigned int cfg = (control_byte >> 2) & 0x07;

     if (f000_bank[cfg] == bank_num)
          return 0xf000;
     if (f800_bank[cfg] == bank_num)
          return 0xf800;
     return 0;
}

int main(int argc, char *argv[])
{
     int i,j,page_count, bank_page, bank_num;
     unsigned int length_lword[4],in_byte, sum, block_byte, page, bank_base, display_control;
     float bytecount,hlength;
     long fsize;
     unsigned int control_byte, speed_low, speed_high = 0x00, start_high;
     int empty = 0;
     
     bytecount = 0;
     page = 0;
     hlength = 2000;

/* If fast mode, double the length of the header tone */
/* and copy fast waveforms to zero_bit and one_bit    */

     if (argc > 3 && !strcmp(argv[3],"f")) {
          strcpy((char *)zero_bit,(const char *)fast_zero_bit);
          strcpy((char *)one_bit,(const char *)fast_one_bit);
          hlength = 4000;
     }

     if (argc > 2) {
	     if ((disk = fopen(argv[1],"rb")) == NULL) {
	          printf("ERROR: unable to open .bin file %s\n",argv[1]);
               exit(1);
          }
	     if ((dest = fopen(argv[2],"wb")) == NULL) {
		     printf("ERROR: unable to create destination %s\n",argv[2]);
               exit(1);
          }

          cheetah_page_count = (int)(sizeof(cheetah) / sizeof(cheetah[0]));

          fseek(disk,0,SEEK_END);
          fsize = ftell(disk);
          if (fsize == 2048) {
               control_byte = 0x18; /* Bank 3=$f000, Bank 2=$f800, write off, ROM off*/
               printf("Bank 3=$f000, Bank 2=$f800, write off, ROM off\n");
               speed_low = 0xc1;
               speed_high = 0x01;
               page_count = 8 + cheetah_page_count;
               bank_num = 2;
          } else if (fsize == 4096) {
               control_byte = 0x08; /* Bank 3=$f000, Bank 1=$f800, write off, ROM off*/
               printf("Bank 3=$f000, Bank 1=$f800, write off, ROM off\n");
               speed_low = 0x42;
               speed_high = 0x02;
               page_count = 16 + cheetah_page_count;
               bank_num = 1;
          } else {
               printf("ERROR!  Source .bin file must be 2048 or 4096 bytes\n");
               exit(1);
          }
          bank_page = 8 - cheetah_page_count;

       printf("fsize = %ld\n", fsize);

/* Write .wav header */

          for(k=0;k<44;k++)
               fputc(header[k],dest);

/* Write game header tone, just a series of alternating zero and one bits */

          for(k=1;k<hlength;k++) {
               put_one_bit();
               put_zero_bit();
          }
       
/* Two zero bits in a row indicate the beginning of the data */
       
          put_zero_bit();

/* Set checksums to 0 */

          cheetah_page = 0;

          while (page < (unsigned int)page_count) {
               if (page == 0) {
                
/* Get last page of game file - it contains the start address of the code */

                    if (fsize == 2048)
                         get_page(7);
                    else
                         get_page(15);
                    printf("\n");
                
/* The first two bytes of data indicate the beginning address of the code */
/* These are placed at ($fe) when the game is loaded */
/* The Cheetah source's first two opcodes are NOP, so either fb00, or fb01 work */
/* If this is a 2k game and it belongs in $f000 then set the start_byte to 1 */
/* This will be read by the Cheetah zero-page code to determine which control byte to use */

                    if (fsize == 2048) {
                         printf("2k game starting at ");
                         if (buffer[0xfd] < 0xf8) {
                              start_byte = 0x01;
                              printf("$f000\n");
                         } else {
                              printf("#f800\n");
                         }
                    } else {
                         printf("4k game starting at $f000\n");
                    }
                    start_high = 0x100 - cheetah_page_count;
                    process_byte(start_byte);
                    /* This is the high-byte of where Cheeta starts*/
                    process_byte(start_high);
                    printf("Start Byte %x\n",start_byte);
                
                    /* This is the control byte, it determines the bankswitching mode of the SC */
                    /*   Bits                Function
                         ------              --------
                         D7-D5               Write Pulse Delay (Set to 0)
                         D4-D2               RAM/ROM Configuration
               
                         Value     $f000     $f800
                         -----     -----     -----
                         000        3        ROM
                         001        1        ROM
                         010        3         1
                         011        1         3
                         100        3        ROM
                         101        2        ROM
                         110        3         2
                         111        2         3
                    */                
                    process_byte(control_byte);
                    empty = 8;
                    for (int cp = 0; cp < 8; cp++) {
                         for(p=0;p<256;p++) {
                              if (cheetah[cp][p] != 0xff) {
                                   empty -= 1;
                                   break;
                              }
                         }
                    }
                    if (empty)
                         printf("Found %d empty pages in Cheetah binary\n", empty);

                    process_byte(page_count - empty);
                
                    /* Game header checksum -- first 8 bytes must add up to 0x55 */
                
                    process_byte((char) (0x55 - start_high - start_byte - control_byte - (page_count - empty) - speed_low - speed_high));
                    process_byte(0x00);
                    process_byte(speed_low);
                    process_byte(speed_high);
               }
          
               /* Get appropriate page */

               /* Write the cheetah page first */
               if (cheetah_page < cheetah_page_count) {
                    empty = 1;
                    for(p=0;p<256;p++) {
                         buffer[p] = cheetah[cheetah_page][p];
                         if (buffer[p] != 0xff)
                              empty = 0;
                    }
                    if (!empty)
                         printf("Loaded Cheetah page %i", cheetah_page);
                    else
                         printf("Skipped loading blank Cheetah page %i", cheetah_page);

                    cheetah_page++;
                    display_control = control_byte;
               } else {
                    empty = 0;
                    get_page(page - cheetah_page_count);
                    display_control = (start_byte == 0) ? 0x1d : 0x19;
               }

               /* If we just got the page, put the page header which consists of two bytes. The first byte */
               /* is a counter that begins at zero for the first page and is incremented by 4 for each      */
               /* subsequent page.  If the value is greater than 0x1f, then 0x1f is subtracted from it.     */

               /* Block byte indicates where the next 256 bytes will load to */
               /* XXXPPPBB, X = useless P = page address, B = ram chip (bank) number. */

               bank_base = get_bank_base(display_control, bank_num);
               if (bank_base != 0)
                    printf(" into page %i of bank %i ($%04x)\n", bank_page, bank_num, bank_base + (bank_page * 256));
               else
                    printf(" into page %i of bank %i (unmapped)\n", bank_page, bank_num);
               
               if (!empty) {
                    block_byte = (bank_page << 2) | (bank_num - 1);

                    if (bytecount == 0) {
                         process_byte(block_byte);
                         sum = 0;

                    /* Get the sum of all 256 bytes of the current page */               
               
                         for(j=0;j<256;j++)
                              sum += (char) buffer[j];
                    
                         /* The second byte of the page header is 0x55 - the first byte - the sum of the 256 bytes of  */
                         /* program data.                                                                              */
                    
                         in_byte = (char) (0x55 - block_byte - sum);
                         process_byte(in_byte);
                    } else {
                         bytecount++;
                    }

                    /* Put the program data */

                    for(j=0;j<256;j++)
                         process_byte(buffer[j]);

                    /* Done with this page, increment page counter */

               }
        
               page++;
     
               /* Get the first byte of the page header ready for next page */
               bank_page += 1;
               if (bank_page >= 8) {
                    bank_num += 1;
                    bank_page = 0;
               }
          }

          /* We are done, put a tone at the end of the game, unnecessary, but a nice touch */

          for(k=1;k<1000;k++) {
               put_one_bit();
               put_zero_bit();
          }

          fclose(disk);

          /* Determine the file length for the WAV chunk of the .wav file */

          flength2 = flength + 36;

          /* Write the file length in hi-byte/lo-byte, hi-word/lo-word format to the .wav file */

          fseek(dest,0x28,SEEK_SET);
          length_lword[3] = 0;
          if (flength > 65535) {
               length_lword[2] = floor(flength / 65536);
               flength -= length_lword[2] * 65536;
          }
          if (flength > 256) {
               length_lword[1] = floor(flength / 256);
               flength -= length_lword[1] * 256;
          }
          length_lword[0] = flength;
          for(i=0;i<4;i++)
               fputc(length_lword[i],dest);

          /* The file length for the RIFF chunk of the .wav file is in flength2 */
          /* Write the file length in hi-byte/lo-byte, hi-word/lo-word format to the .wav file */

          fseek(dest,0x04,SEEK_SET);
          length_lword[3] = 0;
          if (flength2 > 65535) {
               length_lword[2] = floor(flength2 / 65536);
               flength2 -= length_lword[2] * 65536;
          }
          if (flength2 > 256) {
               length_lword[1] = floor(flength2 / 256);
               flength2 -= length_lword[1] * 256;
          }
          length_lword[0] = flength2;
          for(i=0;i<4;i++)
               fputc(length_lword[i],dest);

          fclose(dest);
     } else {
	  printf("Usage: makewav BINFILE WAVFILE s/f\n\n");
     }
     return 0;
}
