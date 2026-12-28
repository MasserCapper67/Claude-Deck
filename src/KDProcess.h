#import <Foundation/Foundation.h>
NSDictionary *KDEnvironment(void);
/// Starts argv in cwd in its own process group. fds: child stdin/stdout/stderr. Returns pid or -errno.
pid_t KDSpawn(NSArray<NSString *> *argv, NSString *cwd, NSDictionary *extraEnv, int in, int out, int err);
/// Starts argv on a new pseudo terminal. Returns pid or -errno and the master fd.
pid_t KDSpawnPty(NSArray<NSString *> *argv, NSString *cwd, int cols, int rows, int *master);
NSString *KDQuote(NSString *s);
/// Runs a shell command. Output is capped at 2 MB. Completion runs on the main queue. Returns pid.
pid_t KDRun(NSString *cmd, NSString *cwd, void (^progress)(NSString *all), void (^done)(int status, NSString *output));
