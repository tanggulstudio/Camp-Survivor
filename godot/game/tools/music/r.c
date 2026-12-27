#include "stb_vorbis.c"
#define TSF_IMPLEMENTATION
#include "tsf.h"
#include <stdio.h>
// r sf3 events.bin out.f32 seconds : events = {float t; int on, bank, prog, key; float vel} sorted by t
typedef struct {float t; int on,bank,prog,key; float vel;} E;
int main(int c,char**v){ tsf*f=tsf_load_filename(v[1]); if(!f){puts("load fail");return 1;} tsf_set_output(f,TSF_STEREO_INTERLEAVED,44100,0); tsf_set_max_voices(f,220);
 if(c<5){int n=tsf_get_presetcount(f);for(int i=0;i<n;i++)printf("%d %s\n",i,tsf_get_presetname(f,i));return 0;}
 FILE*e=fopen(v[2],"rb"); fseek(e,0,SEEK_END); int n=ftell(e)/sizeof(E); rewind(e); E*ev=malloc(n*sizeof(E)); fread(ev,sizeof(E),n,e); fclose(e);
 long N=(long)(atof(v[4])*44100), p=0; float*b=calloc(N*2,4);
 for(int i=0;i<=n;i++){ long t=i<n?(long)(ev[i].t*44100):N; if(t>N)t=N; while(p<t){int k=t-p>512?512:t-p; tsf_render_float(f,b+p*2,k,0); p+=k;} if(i<n){ if(ev[i].on) tsf_bank_note_on(f,ev[i].bank,ev[i].prog,ev[i].key,ev[i].vel); else tsf_bank_note_off(f,ev[i].bank,ev[i].prog,ev[i].key);} }
 FILE*o=fopen(v[3],"wb"); fwrite(b,8,N,o); fclose(o); return 0; }
