extends RefCounted
## アプリの土台の番号と、更新の受け取り先。APK本体を作り直す時だけ変える。アプリ内の更新では替わらない。
## 前の土台は587(2026-12-18。別のアプリ)。更新番号は、587のアプリが199まで、このアプリは土台701が254まで、702が255だけ、703と704は無し、705が256から313まで、706が314から318まで、707が319から341まで、708が342から。
const BASE: int = 708
const BUNDLED_VERSION_FLOOR: int = 341
const FEED: String = "https://raw.githubusercontent.com/shejklgaia-png/-/refs/heads/sera-android-updates/base-708/"
const PUBLIC_KEY_PEM: String = "-----BEGIN PUBLIC KEY-----\nMIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAldtOY/WAzDFpyGsCPrr6\nMv02INvsnscaQecl101pMmoyc51v0n8T83+/NiPpAy//QhpADpGf2MITm1QCPndH\nQzWrPklG5zJPyeLhDxVYNKEG4+r8AH/EafSEfYQJcrabehgfQYM7RytxkZYQj63Y\nzofq6JELUkuNqwfVmmINRqF+5VFtz1DtND8VcEg1oAzC+UW45l1NyhnouZqlfvYb\nil5wwuvi+uJvYWcyuZ3lq0Rkg6WG8J+maJzwIGKtn3R92+OOjGQ3nAcMOzsBHvyC\nC/7bJHzpNBFEbDjnEDtQzmg2HvkeqXl3q7ipxH8Raag3kI2zkF+taxr410d6LAVX\neFF/lVjXamf88hrxHab87KJa3AZDggRveyzbtTMCHnQgQWZOZv1b34aMSIjs++Ba\nYa1mUh0w6gxAj6DROUeeBZzVzjDlL4DYReuj26R+eWlJv0MbT51FQqcgdOGQgeoo\nFk6b/GT4P8UZTl+lOKxqoR6plzegoAlwNKOodkUOQaTLAgMBAAE=\n-----END PUBLIC KEY-----\n"
