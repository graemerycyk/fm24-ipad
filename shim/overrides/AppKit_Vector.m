// An ARM64 arithmetic compatibility test for a local development build.
// Emulate only EOR3. No executable memory allocation or changes to instructions.
#include <stdint.h>
#include <stdbool.h>
typedef __uint128_t vec;
static bool eor3(uint32_t op, vec v[32]) {
    if ((op & 0xffe08000u) != 0xce000000u) return false;
    unsigned d=op&31u, n=(op>>5)&31u, a=(op>>10)&31u, m=(op>>16)&31u;
    v[d] = v[n] ^ v[m] ^ v[a];
    return true;
}
#ifdef VECTOR_TEST
#include <assert.h>
#include <stdio.h>
#include <arm_neon.h>
int main(void) {
    vec v[32];
    for (unsigned i=0;i<32;i++) v[i]=(((vec)(i+19)*29163045)<<64) | ((i+1)*10111337);
    for(unsigned a=0;a<32;a++)for(unsigned m=0;m<32;m++)for(unsigned n=0;n<32;n++)for(unsigned d=0;d<32;d++){
        uint32_t op=0xce000000u | m<<16 | a<<10 | n<<5 | d;
        vec wanted=(vec)veor3q_u8((uint8x16_t)v[n],(uint8x16_t)v[m],(uint8x16_t)v[a]);
        assert(eor3(op,v) && (v[d]==wanted));
        v[d] ^= (vec)(op+1) << (d+1);
    }
    assert(!eor3(0xce200000,v) && !eor3(0xce008000,v) && !eor3(0xd503201f,v));
    puts("EOR3 reference test passed for all 1,048,576 combinations of 4 vector registers.");
}
#else
#ifdef __ARM_FEATURE_SHA3
#error Compile the compatibility layer for the A12 CPU.
#endif
#include <mach-o/getsect.h>
#include <mach-o/dyld.h>
#include <signal.h>
#include <sys/ucontext.h>
#include <sys/sysctl.h>
#include <unistd.h>
#include <stdio.h>
#include <stdatomic.h>
#include <errno.h>
static uintptr_t first,limit;
static atomic_uint batches;
static struct sigaction prior;
static void handleVector(int sig,siginfo_t *si,void *context) {
    int saved=errno;
    ucontext_t *u=context;
    mcontext_t state=u->uc_mcontext;
    uintptr_t pc=state->__ss.__pc;
    uintptr_t cursor=pc;
    if (sig==SIGILL && si && pc>=first && pc<limit && !(pc&3)) {
        while(cursor<limit && cursor-pc<64 && eor3(*(const uint32_t *)cursor,state->__ns.__v))
            cursor+=4;
    }
    if(cursor==pc) {
        static const char other[]="SHIM vector exception outside covered instructions\n";
        (void)write(STDERR_FILENO,other,sizeof(other)-1);
        sigaction(sig,&prior,NULL);
        errno=saved;
        return;
    }
    state->__ss.__pc=cursor;
    unsigned count=atomic_fetch_add_explicit(&batches,1,memory_order_relaxed);
    if(count==0){
        static const char message[]="SHIM completed first vector EOR3 batch\n";
        (void)write(STDERR_FILENO,message,sizeof(message)-1);
    }
    errno=saved;
}
__attribute__((constructor)) static void registerVector(void) {
    int feature=0;
    size_t sz=sizeof(feature);
    if(!sysctlbyname("hw.optional.arm.FEAT_SHA3",&feature,&sz,NULL,0) && feature) return;
    unsigned long length=0;
    first=(uintptr_t)getsectiondata((const struct mach_header_64 *)_dyld_get_image_header(0),"__TEXT","__text",&length);
    if (!first || !length) return;
    limit=first+length;
    struct sigaction action={0};
    if(sigaction(SIGILL,NULL,&prior)!=0 || prior.sa_handler!=SIG_DFL) return;
    sigemptyset(&action.sa_mask);
    action.sa_flags=SA_SIGINFO;
    action.sa_sigaction=handleVector;
    if(!sigaction(SIGILL,&action,NULL)) fprintf(stderr,"SHIM A12 EOR3 adapter ready, %lu text bytes\n",length);
}
void vectorStatus(void) {
    struct sigaction current={0};
    sigaction(SIGILL,NULL,&current);
    fprintf(stderr,"SHIM EOR3 adapter active=%d batches=%u\n",current.sa_sigaction==handleVector,atomic_load(&batches));
}
#endif
