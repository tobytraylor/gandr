#include "compiler_api.h"
#include "resources.h"
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <iterator>
#include <stdexcept>
namespace fs=std::filesystem;
using ftlc_goose::Sources;
struct Bytes {const unsigned char* data;int64_t len;};
extern "C" void ftlc_gandr_init(int,char**);
extern "C" void ftlc_gandr_exit();
extern "C" int32_t gandr_frontend_run();
static Sources* output=nullptr;
extern "C" bool ftlc_gandr_write(Bytes path,Bytes data) {
    if(!output||path.len<0||data.len<0)return false;
    std::string name(reinterpret_cast<const char*>(path.data),std::size_t(path.len));
    if(!name.starts_with("/__ftlc_gandr_generated__/")||name.find("..")!=std::string::npos)return false;
    (*output)[name]=std::string(reinterpret_cast<const char*>(data.data),std::size_t(data.len));return true;
}
static std::string read(const fs::path& path) {
    std::ifstream in(path,std::ios::binary);if(!in)throw std::runtime_error("cannot read "+path.string());
    return std::string(std::istreambuf_iterator<char>(in),{});
}
static void replace(std::string& text,const std::string& old,const std::string& value) {
    auto at=text.find(old);if(at==std::string::npos)throw std::runtime_error("source anchor missing");text.replace(at,old.size(),value);
}
static void lines(const fs::path& list,const fs::path& base,const fs::path& compat,std::vector<std::string>& result) {
    std::ifstream in(list);if(!in)throw std::runtime_error("cannot read "+list.string());
    std::string name;while(std::getline(in,name))if(!name.empty()&&name[0]!='#')
        result.push_back((fs::is_regular_file(compat/name)?compat/name:base/name).string());
}
static int build(const fs::path& source,const fs::path& candidate,bool check) {
    fs::path extension;
    {ftlc_goose::StageTimer timer("resources");extension=GandrResources();}
    const fs::path repo=extension/"framework";
    Sources generated;int status=0;
    {ftlc_goose::StageTimer timer("gsx");output=&generated;
    std::vector<std::string> args={"gandr-embedded",source.string(),"--out","/__ftlc_gandr_generated__","--namespace","app_model"};
    std::vector<char*> argv;for(auto& arg:args)argv.push_back(arg.data());argv.push_back(nullptr);
    setenv("GANDR_PROJECT_ROOT",repo.c_str(),1);
    ftlc_gandr_init(int(args.size()),argv.data());status=gandr_frontend_run();ftlc_gandr_exit();output=nullptr;}
    if(status)return status;
    {ftlc_goose::StageTimer timer("host-inputs");
    // Explicit source export serves the separately pinned browser backend.
    // The native pipeline continues to consume these modules in memory.
    if(const char* directory=std::getenv("FTLC_GANDR_CLIENT_OUT")) {
        fs::create_directories(directory);
        for(const auto& [path,bytes]:generated) {
            std::ofstream file(fs::path(directory)/fs::path(path).filename(),std::ios::binary);
            file.write(bytes.data(),std::streamsize(bytes.size()));
            if(!file)throw std::runtime_error("cannot export client source");
        }
    }
    const fs::path host="/__ftlc_gandr_generated__/application.goose";
    auto text=read(repo/"packages/server/application.goose");
    replace(text,"import application_dev from \"./development\";","import application_dev from \""+(repo/"packages/server/development").string()+"\";");
    replace(text,"import http_policy from \"./native\";","import http_policy from \""+(repo/"packages/server/native").string()+"\";");
    replace(text,"import gzip_response from \"./native/gzip_response\";","import gzip_response from \""+(repo/"packages/server/native/gzip_response").string()+"\";");
    replace(text,"import compress from \"./third_party/goose_compress\";","import compress from \""+(repo/"packages/server/third_party/goose_compress").string()+"\";");
    generated[host.string()]=std::move(text);generated["/__ftlc_gandr_generated__/ports.goose"]=read(repo/"build/config/ports.goose");
    }
    const fs::path host="/__ftlc_gandr_generated__/application.goose";
    std::string c;status=ftlc_goose::EmitGoose(host,c,generated,check);if(status||check)return status;
    ftlc_goose::NativeInputs native;
    {ftlc_goose::StageTimer timer("native-inputs");auto uv=extension/"native/libuv",br=extension/"native/compression/brotli/c";
    native.sources.push_back((repo/"packages/server/transport.c").string());
    lines(uv/"core-source-files.txt",uv/"src",uv/"nonexistent",native.sources);
    lines(uv/"linux-unix-source-files.txt",uv/"src/unix",uv/"src/ftlc",native.sources);
    for(const auto& dir:{br/"common",br/"enc"})for(const auto& file:fs::directory_iterator(dir))if(file.path().extension()==".c")native.sources.push_back(file.path().string());
    native.sources.push_back((extension/"native/compression/gzip/gzip_module.static.c").string());
    for(const auto& file:{"crc32.c","deflate.c"})native.sources.push_back((repo/"packages/server/third_party/goose_compress/shim"/file).string());
    native.flags={"-D_GNU_SOURCE","-D_FILE_OFFSET_BITS=64","-D_LARGEFILE_SOURCE","-DGANDR_STATIC_BROTLI","-DGANDR_STATIC_GZIP"};
    for(const auto& dir:{uv/"include",uv/"src",uv/"src/unix",br.parent_path()/"include",br/"common",br/"enc",repo/"packages/server",extension/"sdk"})native.flags.push_back("-I"+dir.string());
    }
    if(std::getenv("FTLC_GOOSE_TRACE"))std::fprintf(stderr,"gandr-native: %zu generated modules, %zu C source inputs\n",generated.size(),native.sources.size());
    return ftlc_goose::CompileC(host.string()+".generated.c",c,candidate,native);
}
int main(int argc,char** argv) {
    if(argc<3||(std::strcmp(argv[1],"build")&&std::strcmp(argv[1],"check"))){std::fprintf(stderr,"usage: gandr-native build APP.gsx [-o SERVER]\n       gandr-native check APP.gsx\n");return 2;}
    bool check=!std::strcmp(argv[1],"check");
    if((check&&argc!=3)||(!check&&argc!=3&&!(argc==5&&!std::strcmp(argv[3],"-o"))))return 2;
    fs::path source=fs::absolute(argv[2]);if(source.extension()!=".gsx"||!fs::is_regular_file(source))return 2;
    auto target=argc==5?fs::absolute(argv[4]):fs::path(source).replace_extension(".server");
    return ftlc_goose::RunWithOutput(target,check,[&](const fs::path& candidate){try{return build(source,candidate,check);}catch(const std::exception& e){std::fprintf(stderr,"gandr-native: %s\n",e.what());return 1;}});
}
