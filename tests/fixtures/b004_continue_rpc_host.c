/* Deterministic test capability. No Goose pointer survives a call. */
#include "goose.h"
#include <stdint.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <assert.h>
typedef struct { const uint8_t *data; int64_t len; } Bytes;
typedef struct { int64_t id; int32_t tag,kind; bool live; } TestOp;
typedef struct { int64_t id; int gets,turns,replies,status; int32_t last_turn; int64_t value; } TestRequest;
static TestOp ops[256]; static TestRequest requests[64];
static int64_t clock_now; static bool deny_turn; static int adapter_cancels;
static TestRequest *request(int64_t id) {
 for(int i=0;i<64;i++)if(requests[i].id==id)return &requests[i];
 for(int i=0;i<64;i++)if(!requests[i].id){requests[i].id=id;return &requests[i];}
 abort();
}
static bool add(int64_t id,int32_t tag,int kind) {
 for(int i=0;i<256;i++)assert(!ops[i].live||ops[i].id!=id||ops[i].tag!=tag);
 for(int i=0;i<256;i++)if(!ops[i].live){ops[i]=(TestOp){id,tag,kind,true};return true;}
 return false;
}
int64_t r_now(void){return clock_now;}
bool r_request_body(int64_t id,gs_rref out){TestRequest *r=request(id);*r=(TestRequest){.id=id};gs_bld_append(out,"5000",4);return true;}
bool r_get(int64_t id,int32_t tag,int32_t port,Bytes path){(void)port;assert(path.len>0&&path.data[0]=='/');assert(tag>0);request(id)->gets++;return add(id,tag,1);}
bool r_timer(int64_t id,int32_t tag,int64_t delay){
 assert(delay>=0);assert(tag==-1||tag>0);
 if(tag>0){assert(delay==0);if(deny_turn)return false;TestRequest *r=request(id);assert(tag>r->last_turn);r->last_turn=tag;r->turns++;}
 return add(id,tag,tag>0?2:3);
}
bool r_cancel(int64_t id,int32_t tag){for(int i=0;i<256;i++)if(ops[i].live&&ops[i].id==id&&ops[i].tag==tag){ops[i].live=false;return true;}return false;}
bool r_adapter_cancel(int64_t id,int32_t tag){
 for(int i=0;i<256;i++)if(ops[i].live&&ops[i].id==id&&ops[i].tag==tag){assert(ops[i].kind==1);adapter_cancels++;return r_cancel(id,tag);}
 abort();
}
bool r_reply_type(int64_t id,int32_t status,int32_t mime,Bytes body){
 (void)mime;TestRequest *r=request(id);r->replies++;r->status=status;
 if(status==200){assert(body.len>0&&body.len<64);char text[64];memcpy(text,body.data,(size_t)body.len);text[body.len]=0;char *end;r->value=strtoll(text,&end,10);assert(*end==0);}
 return true;
}
void r_test_reset(void){memset(ops,0,sizeof ops);memset(requests,0,sizeof requests);clock_now=0;deny_turn=false;adapter_cancels=0;}
void r_test_clock(int64_t now){assert(now>=clock_now);clock_now=now;}
void r_test_deny(bool deny){deny_turn=deny;}
int32_t r_test_tag(int64_t id,int32_t kind){for(int i=0;i<256;i++)if(ops[i].live&&ops[i].id==id&&ops[i].kind==kind)return ops[i].tag;return 0;}
int32_t r_test_count(int64_t id,int32_t kind){int n=0;for(int i=0;i<256;i++)if(ops[i].live&&ops[i].id==id&&(kind==0||ops[i].kind==kind))n++;return n;}
int32_t r_test_gets(int64_t id){return request(id)->gets;}
int32_t r_test_turns(int64_t id){return request(id)->turns;}
int32_t r_test_status(int64_t id){return request(id)->status;}
int32_t r_test_replies(int64_t id){return request(id)->replies;}
int64_t r_test_value(int64_t id){return request(id)->value;}
int32_t r_test_adapter_cancels(void){return adapter_cancels;}
