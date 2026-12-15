# lang/java.sh: Java checks for the git hooks, sourced by ../_run.sh.
# Active when the repository root has pom.xml, build.gradle or build.gradle.kts.
#   pre-commit: Spotless check when the build configures Spotless and a .java
#               file is staged; without Spotless it says so and passes
#   pre-push:   unit tests (Maven/Gradle `test`; *IT integration tests stay in CI)
# The Maven / Gradle wrapper is used when the repository has one.

java_present() { [ -f pom.xml ] || [ -f build.gradle ] || [ -f build.gradle.kts ]; }

java_build() {
  if [ -f pom.xml ]; then
    if [ -f mvnw ]; then sh ./mvnw -B -ntp "$@"; return; fi
    need mvn "or commit the Maven wrapper, mvnw" || return
    mvn -B -ntp "$@"
  else
    if [ -f gradlew ]; then sh ./gradlew "$@"; return; fi
    need gradle "or commit the Gradle wrapper, gradlew" || return
    gradle "$@"
  fi
}

java_pre_commit() {
  java_present || return 0
  collect_staged '*.java' || return 1
  [ ${#STAGED[@]} -gt 0 ] || return 0
  if [ -f pom.xml ]; then
    if ! grep -q 'spotless-maven-plugin' pom.xml; then
      say "java: no Spotless in pom.xml, formatting not checked"
      return 0
    fi
    java_build -q spotless:check
  else
    if ! grep -qs 'com.diffplug.spotless' build.gradle build.gradle.kts; then
      say "java: no Spotless in the Gradle build, formatting not checked"
      return 0
    fi
    java_build -q spotlessCheck
  fi
}

java_pre_push() {
  java_present || return 0
  say "java: unit tests"
  java_build -q test
}
