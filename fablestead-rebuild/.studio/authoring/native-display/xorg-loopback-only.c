#define _GNU_SOURCE
#include <dlfcn.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <netinet/ip.h>
#include <errno.h>

/* Test-renderer process only: never expose X11 INET listeners off loopback. */
int bind(int fd, const struct sockaddr *addr, socklen_t len) {
    int (*real_bind)(int,const struct sockaddr*,socklen_t)=dlsym(RTLD_NEXT,"bind");
    if (!real_bind) { errno=ENOSYS; return -1; }
    if (addr && addr->sa_family==AF_INET && len>=sizeof(struct sockaddr_in)) {
        struct sockaddr_in local=*(const struct sockaddr_in*)addr;
        local.sin_addr.s_addr=htonl(INADDR_LOOPBACK);
        return real_bind(fd,(const struct sockaddr*)&local,sizeof(local));
    }
    if (addr && addr->sa_family==AF_INET6 && len>=sizeof(struct sockaddr_in6)) {
        struct sockaddr_in6 local=*(const struct sockaddr_in6*)addr;
        local.sin6_addr=in6addr_loopback;
        local.sin6_scope_id=0;
        return real_bind(fd,(const struct sockaddr*)&local,sizeof(local));
    }
    return real_bind(fd,addr,len);
}
