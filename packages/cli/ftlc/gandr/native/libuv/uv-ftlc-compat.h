/* FTLC Linux header completion: declarations from the system Linux headers,
 * without changing libuv's source or its runtime behavior. */
#include <linux/if.h>
#include <linux/in.h>
#include <linux/if_packet.h>
#include <linux/tty.h>

/* FTLC's Linux headers omit these glibc/kernel declarations. Values and
 * layouts match the Linux UAPI; libuv still performs the real syscalls. */
int dup3(int oldfd, int newfd, int flags);
#ifndef TIOCGPTN
# define TIOCGPTN 0x80045430
#endif
#ifndef IP_RECVERR
# define IP_RECVERR 11
#endif
#ifndef IPV6_RECVERR
# define IPV6_RECVERR 25
#endif
#ifndef IP_ADD_SOURCE_MEMBERSHIP
# define IP_ADD_SOURCE_MEMBERSHIP 39
#endif
#ifndef IP_DROP_SOURCE_MEMBERSHIP
# define IP_DROP_SOURCE_MEMBERSHIP 40
#endif
#ifndef MCAST_JOIN_SOURCE_GROUP
# define MCAST_JOIN_SOURCE_GROUP 46
#endif
#ifndef MCAST_LEAVE_SOURCE_GROUP
# define MCAST_LEAVE_SOURCE_GROUP 47
#endif
#ifndef IFF_UP
# define IFF_UP 0x1
#endif
#ifndef IFF_RUNNING
# define IFF_RUNNING 0x40
#endif
#ifndef IFF_LOOPBACK
# define IFF_LOOPBACK 0x8
#endif
struct ip_mreq_source {
  struct in_addr imr_multiaddr;
  struct in_addr imr_interface;
  struct in_addr imr_sourceaddr;
};
struct group_source_req {
  unsigned int gsr_interface;
  struct sockaddr_storage gsr_group;
  struct sockaddr_storage gsr_source;
};
/* Layout witness for FTLC's abbreviated sockaddr_ll declaration. */
struct uv_ftlc_sockaddr_ll_layout {
  unsigned short sll_family;
  unsigned short sll_protocol;
  int sll_ifindex;
  unsigned short sll_hatype;
  unsigned char sll_pkttype;
  unsigned char sll_halen;
  unsigned char sll_addr[8];
};
