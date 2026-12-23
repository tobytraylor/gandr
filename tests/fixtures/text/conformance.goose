import std;
import os;
import __MODEL__;
namespace model=__MODEL__;
fn check(value:bool,label:const u8[:]){assert(value);print("PASS ",label);}
fn main(){
    var s=model::initial();var q=model::Writes{};
    check(model::valid(s),"canonical owned text image is valid");
    let initial=s;var malformed=s;malformed.v0.len=257;check(!model::valid(malformed),"oversized image text rejects before resumption");
    malformed=s;malformed.v0.bytes[255]=1;check(!model::valid(malformed),"noncanonical tail bytes reject");
    malformed=s;malformed.v0.len=1;malformed.v0.bytes=[0;256];malformed.v0.bytes[0]=255;check(!model::valid(malformed),"malformed UTF-8 image rejects");
    __STAGE__
    check(s==initial,"ordinary reads remain committed after staging text");check(q.mask!=0,"text writes stage in the shared write queue");
    let projected=model::project(s,q);check(model::view(projected.v0)=="__EXPECTED__","latest projection previews owned text without publication");
    check(model::commit(s,q)!=0&&model::view(s.v0)=="__EXPECTED__","microtask-equivalent commit publishes source text");
    check(model::view(s.v1)=="__EXPECTED__","dependent text memo updates coherently");
    __REPEAT__
    check(q.mask==0,"equal string bytes suppress redundant writes");
    q.p0=s.v0;q.p0.bytes[255]=1;q.mask=1;let before=s;check(model::commit(s,q)==0&&s==before,"invalid queued storage rejects transactionally");
    __INPUT_CHECKS__
    var html:u8[>..]=[];model::html(html,s);check(find(html,"__EXPECTED__")>=0,"native rendering reads the committed owned text");
    let argv=args();if argv.len>1{let image:model::State[1]=[s];assert(write_file(argv[1],image.to_bytes()));}
}
