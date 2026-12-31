#include "resources.h"
#include "resource_data.h"
#include <fstream>
#include <iterator>
#include <stdexcept>
#include <string>
#include <cstdio>
#include <cstdlib>
#include <unistd.h>
namespace fs=std::filesystem;
const char* GandrResourceId(){return bundle_id;}
static void validate(const fs::path& root) {
    if(fs::is_symlink(root)||!fs::is_directory(root))throw std::runtime_error("invalid resource directory");
    for(const auto& file:bundled_sources) {
        auto path=root/file.path;
        if(fs::is_symlink(path)||!fs::is_regular_file(path))throw std::runtime_error("missing or linked compiler resource: "+path.string());
        std::ifstream in(path,std::ios::binary);std::string bytes(std::istreambuf_iterator<char>(in),{});
        if(bytes.size()!=file.size||bytes.compare(0,bytes.size(),file.bytes,file.size))throw std::runtime_error("modified compiler resource: "+path.string());
    }
}
fs::path GandrResources() {
    fs::path base;
    if(const char* p=std::getenv("FTLC_GANDR_RESOURCE_CACHE"))base=p;
    else if(const char* p=std::getenv("XDG_CACHE_HOME"))base=fs::path(p)/"ftlc-goose/gandr";
    else if(const char* p=std::getenv("HOME"))base=fs::path(p)/".cache/ftlc-goose/gandr";
    else base=fs::temp_directory_path()/("ftlc-goose-gandr-"+std::to_string(getuid()));
    fs::create_directories(base);
    auto target=base/bundle_id;
    if(!fs::exists(target)) {
        std::string pattern=(base/(".prepare-"+std::string(bundle_id)+"-XXXXXX")).string();
        char* dir=mkdtemp(pattern.data());if(!dir)throw std::runtime_error("cannot prepare source bundle");
        fs::path temporary=dir;
        try {
            for(const auto& file:bundled_sources) {
                auto path=temporary/file.path;fs::create_directories(path.parent_path());
                std::ofstream out(path,std::ios::binary);out.write(file.bytes,std::streamsize(file.size));
                if(!out)throw std::runtime_error("cannot write source bundle");
            }
            std::error_code error;fs::rename(temporary,target,error);
            if(error&&!fs::exists(target))throw std::runtime_error("cannot publish source bundle: "+error.message());
            if(fs::exists(temporary))fs::remove_all(temporary);
        } catch(...) {fs::remove_all(temporary);throw;}
    }
    validate(target);
    if(std::getenv("FTLC_GOOSE_TRACE"))std::fprintf(stderr,"gandr-native: validated source bundle %s\n",bundle_id);
    return target;
}
