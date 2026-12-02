extern void *dlopen(const char*,int); extern char *dlerror(void); extern int printf(const char*,...);
extern void *objc_getClass(const char*);
int main(int c,char**v){ void*h=dlopen(v[1],2); printf("h=%p err=%s\n",h,h?"":dlerror()); if(h){ const char*n[]={"SiriUIViewController","AFUISiriViewController","SiriUIContentButton","SUICBubbleView",0}; int i; for(i=0;n[i];i++) printf("%s=%p\n",n[i],objc_getClass(n[i])); } return 0; }
